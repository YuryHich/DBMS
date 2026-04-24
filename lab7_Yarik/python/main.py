"""
Периодически читает xml_deadlock_report из XEL-файла через SQL Server
(`sys.fn_xe_file_target_read_file`) и отправляет SMTP-уведомления о новых дедлоках.

XML из `event_data` не обязателен для детекции «нового события»: достаточно строки из XE.
Дополнительно разбирается `<deadlock>` для краткой сводки (жертва, keylock, owner/waiter).
"""

import hashlib
import json
import logging
import smtplib
import time
import xml.etree.ElementTree as ET
from email.message import EmailMessage
from pathlib import Path
from typing import Any

import pymssql
from config import Settings

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(name)s %(message)s",
)
log = logging.getLogger("deadlock_notifier")


def load_state(path: Path) -> dict[str, Any]:
    if not path.exists():
        return {"seen_hashes": [], "baseline_done": False}
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (json.JSONDecodeError, OSError) as e:
        log.warning("Не удалось прочитать state %s: %s — начинаем заново", path, e)
        return {"seen_hashes": [], "baseline_done": False}
    seen = data.get("seen_hashes")
    if not isinstance(seen, list):
        seen = []
    baseline_done = bool(data.get("baseline_done"))
    return {"seen_hashes": seen, "baseline_done": baseline_done}


def save_state(path: Path, seen_hashes: list[str], baseline_done: bool) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    payload = {"seen_hashes": seen_hashes, "baseline_done": baseline_done}
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")


def normalize_event_data(raw: object) -> str:
    """Приводит event_data к str."""
    if raw is None:
        return ""
    if isinstance(raw, memoryview):
        raw = raw.tobytes()
    if isinstance(raw, bytes):
        for enc in ("utf-16-le", "utf-8"):
            try:
                return raw.decode(enc)
            except UnicodeDecodeError:
                continue
        return raw.decode("utf-8", errors="replace")
    return str(raw)


def event_fingerprint(event_data: str, file_name: str | None) -> str:
    """Идентичность события: как отдаёт SQL (после normalize_event_data) + имя файла XE."""
    raw = f"{file_name or ''}\n{event_data}"
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()


def summarize_deadlock_xml(event_data: str) -> str:
    """Человекочитаемая сводка по графу блокировок."""
    text = normalize_event_data(event_data)
    if not text.strip():
        return "(пустой event_data)"
    try:
        root = ET.fromstring(text)
    except ET.ParseError as e:
        return f"(XML не разобран: {e})"

    lines: list[str] = []

    victims = root.findall(".//victimProcess")
    if victims:
        ids = [v.get("id") or "?" for v in victims]
        lines.append("Жертва (victimProcess): " + ", ".join(ids))

    keylocks = root.findall(".//keylock") or root.findall(".//pagelock")

    for idx, kl in enumerate(keylocks, start=1):
        obj = kl.get("objectname") or kl.get("objectName") or "?"
        mode = kl.get("mode") or "?"
        lines.append(f"Ресурс #{idx}: {obj} (mode={mode})")
        for owner in kl.findall("owner-list/owner"):
            lines.append(f"  owner: process={owner.get('id')} mode={owner.get('mode')}")
        for waiter in kl.findall("waiter-list/waiter"):
            req = waiter.get("requestType") or ""
            lines.append(
                f"  waiter: process={waiter.get('id')} mode={waiter.get('mode')} {req}".rstrip()
            )

    processes = root.findall(".//process")
    for p in processes[:6]:
        pid = p.get("spid") or "?"
        app = p.get("clientapp") or "?"
        db = p.get("currentdbname") or "?"
        lines.append(f"SPID {pid}: app={app}, db={db}")

    if len(processes) > 6:
        lines.append(f"... и ещё процессов: {len(processes) - 6}")

    return "\n".join(lines) if lines else "(в XML не найдены deadlock/keylock/process — см. сырое тело)"


def fetch_deadlock_rows(settings: Settings) -> list[tuple[str, str | None]]:
    conn = pymssql.connect(
        server=settings.mssql_host,
        port=settings.mssql_port,
        user=settings.mssql_user,
        password=settings.mssql_password,
        database=settings.mssql_database,
        login_timeout=30,
        timeout=120,
    )
    try:
        with conn.cursor() as cur:
            cur.execute(settings.XE_QUERY, (settings.xe_file_pattern,))
            rows: list[tuple[str, str | None]] = []
            for event_data, file_name in cur.fetchall() or []:
                if event_data is None:
                    continue
                text = normalize_event_data(event_data)
                rows.append((text, str(file_name) if file_name is not None else None))
            return rows
    finally:
        conn.close()


def send_deadlock_email(settings: Settings, body: str) -> None:
    msg = EmailMessage()
    msg["Subject"] = settings.email_subject
    msg["From"] = settings.email_from
    msg["To"] = settings.email_to
    msg.set_content(body)

    with smtplib.SMTP(settings.smtp_host, settings.smtp_port, timeout=30) as smtp:
        if settings.smtp_use_tls:
            smtp.starttls()
        if settings.smtp_user:
            smtp.login(settings.smtp_user, settings.smtp_password or "")
        smtp.send_message(msg)
    log.info("Отправлено уведомление на %s", settings.email_to)


def process_cycle(settings: Settings) -> None:
    state = load_state(settings.state_file)
    seen: set[str] = set(state["seen_hashes"])
    baseline_done: bool = state["baseline_done"]

    rows = fetch_deadlock_rows(settings)
    current: dict[str, tuple[str, str | None]] = {}
    for event_data, file_name in rows:
        fp = event_fingerprint(event_data, file_name)
        current[fp] = (event_data, file_name)

    if not baseline_done:
        merged = sorted(seen | set(current.keys()))
        save_state(settings.state_file, merged, baseline_done=True)
        log.info(
            "Первичная синхронизация: зафиксировано %s событий в XEL, уведомления не отправлялись",
            len(current),
        )
        return

    new_fps = [fp for fp in current if fp not in seen]
    log.info(
        "XE: строк=%s, уникальных событий=%s, уже в state=%s, новых=%s",
        len(rows),
        len(current),
        len(seen),
        len(new_fps),
    )
    if not new_fps:
        return

    for fp in new_fps:
        event_data, file_name = current[fp]
        summary = summarize_deadlock_xml(event_data)
        preview = event_data if len(event_data) <= 8000 else event_data[:8000] + "\n... [обрезано]"
        body = (
            "Зафиксирован новый deadlock (xml_deadlock_report).\n\n"
            f"file_name: {file_name}\n\n"
            "--- Сводка по XML (блокировки / процессы) ---\n"
            f"{summary}\n\n"
            "--- Сырой event_data (фрагмент) ---\n"
            f"{preview}\n"
        )
        send_deadlock_email(settings, body)
        seen.add(fp)

    save_state(settings.state_file, sorted(seen), baseline_done=True)
    log.info("Обработано новых deadlock-событий: %s", len(new_fps))


def main() -> None:
    settings = Settings()
    log.info(
        "Старт: poll=%ss, mssql=%s:%s, xe_pattern=%s, smtp=%s:%s",
        settings.poll_interval_seconds,
        settings.mssql_host,
        settings.mssql_port,
        settings.xe_file_pattern,
        settings.smtp_host,
        settings.smtp_port,
    )
    while True:
        log.info("Проверка на наличие deadlock-событий...")
        try:
            process_cycle(settings)
        except pymssql.Error as e:
            log.exception("Ошибка SQL Server: %s", e)
        except OSError as e:
            log.exception("Ошибка сети/SMTP/файла: %s", e)
        except smtplib.SMTPException as e:
            log.exception("Ошибка SMTP: %s", e)
        time.sleep(settings.poll_interval_seconds)


if __name__ == "__main__":
    main()
