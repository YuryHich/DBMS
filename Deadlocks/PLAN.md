# Lab 7: Deadlocks, Alerts, Extended Events

## Цель

Настроить мониторинг и уведомления о дедлоках в базе **LibDB** на таблице **Users** с использованием:
- Database Mail для отправки уведомлений
- Extended Events для перехвата deadlock events
- SQL Agent Job для автоматической проверки XEL-файлов

> **Важно:** На Linux (Docker) SQL Agent AlertEngine отключён — вместо Alert используется Job, который каждые 30 секунд проверяет XEL-файл и отправляет email через Database Mail.

## Параметры сценария

- Контейнер: `sql1`
- База: `LibDB`
- Таблица для deadlock: `Users`
- MailHog: ports 8025 (web), 1025 (SMTP)
- XEL path: `/var/opt/mssql/xel/deadlocks.xel`

## Предусловия

1. Docker контейнеры запущены (`docker compose up -d`)
2. База `LibDB` существует (из DbInitScript.sql)
3. В таблице `Users` есть минимум 2 записи

## Что выполняет `setup.sql`

1. **Проверка SQL Agent** — статус сервиса
2. **Настройка Database Mail** — включение XPs, создание аккаунта и профиля для MailHog
3. **Тест Email** — отправка тестового письма
4. **SQL Agent Mail Profile** — настройка профиля для агента
5. **Создание Operator** — получатель уведомлений DBATeam
6. **Extended Events Session** — сессия `DeadlockCapture` для xml_deadlock_report
7. **deadlock_tracker table** — таблица для отслеживания обработанных событий
8. **SQL Agent Job** — `Deadlock Email Notifier` каждые 30 секунд

## Как проверить результат

1. Проверить XE сессию:
```sql
SELECT name, create_time FROM sys.dm_xe_sessions WHERE name = 'DeadlockCapture';
```

2. Проверить SQL Agent Job:
```sql
SELECT j.name, j.enabled FROM msdb.dbo.sysjobs j WHERE j.name = 'Deadlock Email Notifier';
```

3. Проверить Operator:
```sql
SELECT name, email_address FROM msdb.dbo.sysoperators;
```

4. Проверить Database Mail:
```sql
SELECT TOP 10 sent_status, subject, sent_date FROM msdb.dbo.sysmail_sentitems ORDER BY sent_date DESC;
```

## Симуляция_deдлока

Запустить в двух терминалах:

```bash
# Terminal 1
docker exec sql1 /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P 'YourStrongPassw0rd!' -C -i Deadlocks/deadlock_session1.sql

# Terminal 2 (сразу после запуска первого)
docker exec sql1 /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P 'YourStrongPassw0rd!' -C -i Deadlocks/deadlock_session2.sql
```

Одна сессия получит ошибку **1205** (deadlock victim), другая — COMMIT.

Проверить письмо в MailHog: **http://localhost:8025**

## Прочесть XEL файл

```sql
SELECT
    xdr.value('@timestamp', 'datetime2') AS event_time,
    xdr.value('(data[@name="xml_report"]/value)[1]', 'nvarchar(max)') AS deadlock_xml
FROM (
    SELECT CAST(event_data AS XML) AS event_data
    FROM sys.fn_xe_file_target_read_file('/var/opt/mssql/xel/deadlocks*.xel', NULL, NULL, NULL)
) AS data
CROSS APPLY event_data.nodes('event') AS XEventData(xdr)
WHERE xdr.value('@name', 'varchar(50)') = 'xml_deadlock_report';
```

## Типовые проблемы

- Job не отправляет email: не настроен `sqlagent.databasemailprofile` — нужно выполнить `mssql-conf set sqlagent.databasemailprofile DefaultMailProfile` и перезапустить контейнер
- XEL файл пустой: сессия не запущена — `ALTER EVENT SESSION DeadlockCapture ON SERVER STATE = START`
- Deadlock не происходит: убедитесь что нет открытых транзакций — `SELECT session_id FROM sys.dm_exec_sessions WHERE open_transaction_count > 0`

## Повторный запуск

Скрипт поддерживает повторный запуск — старые объекты удаляются и создаются заново.