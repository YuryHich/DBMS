# Лабораторная работа №7 — Дедлоки, алерты, Extended Events

## Контекст: что и зачем

**Дедлок (deadlock)** — ситуация, когда две сессии взаимно блокируют друг друга и ни одна не может продолжить. SQL Server автоматически выбирает «жертву» (одну из сессий) и откатывает её транзакцию с ошибкой 1205.

В этой работе мы:

1. Настроим **MailHog** — фейковый SMTP-сервер для перехвата писем
2. Настроим **Database Mail** — SQL Server будет отправлять туда уведомления
3. Создадим **оператора** — получателя уведомлений
4. Создадим **Extended Events session** — для записи XML-отчётов о дедлоках в файл
5. Создадим **SQL Agent Job** — для автоматической отправки email при обнаружении дедлока в XEL
6. **Сымитируем дедлок** и убедимся что всё сработало

> **Важно: почему Job, а не Alert?** На Windows SQL Agent использует AlertEngine, который мониторит Windows Event Log и при появлении ошибки 1205 автоматически срабатывает. **На Linux (и в Docker) AlertEngine отключён** — это [официально задокументированное ограничение](https://learn.microsoft.com/en-us/sql/linux/sql-server-linux-editions-and-components-2022) (раздел «Unsupported features → SQL Server Agent → Alerts»). В логе агента это видно как `[375] Warning: The AlertEngine engine has been disabled`. Поэтому вместо алерта мы используем SQL Agent Job, который каждые 30 секунд проверяет XEL-файл на новые дедлоки и шлёт письмо через Database Mail.

---

## Шаг 0. Инфраструктура (docker-compose.yml)

Добавь в свой `docker-compose.yml` контейнер MailHog. Итоговый файл должен содержать примерно следующее:

```yaml
version: '3.9'
services:
  sql1:
    image: mcr.microsoft.com/mssql/server:2022-latest
    platform: linux/amd64
    environment:
      - ACCEPT_EULA=Y
      - MSSQL_SA_PASSWORD=YourStrongPassw0rd!
      - MSSQL_AGENT_ENABLED=true
    ports:
      - '14331:1433'
    volumes:
      - ./volumes/sql1/data:/var/opt/mssql
      - ./volumes/shared/backup:/var/opt/mssql/backup
      - ./volumes/shared/xel:/var/opt/mssql/xel

  sql2:
    image: mcr.microsoft.com/mssql/server:2022-latest
    platform: linux/amd64
    environment:
      - ACCEPT_EULA=Y
      - MSSQL_SA_PASSWORD=YourStrongPassw0rd!
      - MSSQL_AGENT_ENABLED=true
    ports:
      - '14332:1433'
    volumes:
      - ./volumes/sql2/data:/var/opt/mssql
      - ./volumes/shared/backup:/var/opt/mssql/backup

  mailhog:
    image: mailhog/mailhog:latest
    ports:
      - '8025:8025'   # Web UI — открывай в браузере
      - '1025:1025'   # SMTP — SQL Server будет слать письма сюда
```

> **Важно:** `MSSQL_AGENT_ENABLED=true` включает SQL Server Agent.

Создай папку для `.xel` файлов:

```bash
mkdir -p ./volumes/shared/xel
```

Запусти:

```bash
docker compose up -d
```

Проверь что всё поднялось:

```bash
docker compose ps
```

Также нужно настроить Database Mail профиль для агента через `mssql-conf` внутри контейнера. Без этого агент не сможет отправлять письма из джобов:

```bash
docker exec <имя_контейнера_sql1> /opt/mssql/bin/mssql-conf set sqlagent.databasemailprofile DefaultMailProfile
docker restart <имя_контейнера_sql1>
```

Имя `DefaultMailProfile` должно совпадать с `@profile_name` из шага 2.3.

---

## Шаг 1. Проверка подключения и SQL Agent

Подключись в DBeaver к `localhost:14331` (SA / YourStrongPassw0rd!).

```sql
-- Проверяем имя сервера
SELECT @@SERVERNAME AS ServerName, @@VERSION AS Version;

-- Проверяем что SQL Agent запущен
-- Должно быть: status_desc = Running
SELECT
    dss.status,
    dss.status_desc
FROM sys.dm_server_services dss
WHERE dss.servicename LIKE 'SQL Server Agent%';
```

Если Agent не запущен — пересоздай контейнер с переменной `MSSQL_AGENT_ENABLED=true` (см. шаг 0).

---

## Шаг 2. Настройка Database Mail

**Database Mail** — встроенный механизм отправки email из SQL Server. Мы направим его на MailHog.

### 2.1 Включить функцию Database Mail

```sql
-- По умолчанию Database Mail отключён. Включаем через sp_configure.
EXEC sp_configure 'show advanced options', 1;
RECONFIGURE;

EXEC sp_configure 'Database Mail XPs', 1;
RECONFIGURE;
```

### 2.2 Создать Mail Account

Account — это настройки SMTP-подключения (откуда, куда, сервер).

```sql
-- Создаём аккаунт, который будет слать письма через MailHog
EXEC msdb.dbo.sysmail_add_account_sp
    @account_name        = 'MailHogAccount',
    @email_address       = 'sqlserver@local.test',
    @display_name        = 'SQL Server Notifications',
    @mailserver_name     = 'mailhog',   -- имя контейнера в docker-сети
    @port                = 1025,
    @enable_ssl          = 0,
    @username            = '',
    @password            = '';
```

### 2.3 Создать Mail Profile

Profile — именованный набор аккаунтов. SQL Agent использует именно profile.

```sql
EXEC msdb.dbo.sysmail_add_profile_sp
    @profile_name = 'DefaultMailProfile',
    @description  = 'Default profile for alerts';

-- Привязываем аккаунт к профилю
EXEC msdb.dbo.sysmail_add_profileaccount_sp
    @profile_name  = 'DefaultMailProfile',
    @account_name  = 'MailHogAccount',
    @sequence_number = 1;

-- Делаем профиль публичным (доступным для SQL Agent)
EXEC msdb.dbo.sysmail_add_principalprofile_sp
    @profile_name  = 'DefaultMailProfile',
    @principal_name = 'public',
    @is_default    = 1;
```

### 2.4 Проверить отправку

```sql
-- Отправляем тестовое письмо
EXEC msdb.dbo.sp_send_dbmail
    @profile_name = 'DefaultMailProfile',
    @recipients   = 'admin@test.local',
    @subject      = 'Test from SQL Server',
    @body         = 'Database Mail is working!';
```

Открой браузер: **[http://localhost:8025](http://localhost:8025)** — там должно появиться письмо в MailHog.

Проверь статус отправки:

```sql
-- Смотрим статус последних отправленных писем
-- sent = успешно, failed = ошибка
SELECT TOP 10
    sent_status,
    subject,
    sent_date,
    send_request_date
FROM msdb.dbo.sysmail_sentitems
ORDER BY sent_date DESC;

-- Если были ошибки - смотрим лог
SELECT TOP 10 *
FROM msdb.dbo.sysmail_log
ORDER BY log_date DESC;
```

---

## Шаг 3. Настройка SQL Agent Mail Profile

SQL Agent должен знать, какой **Database Mail**-профиль использовать для отправки писем из джобов.

**В Linux и Docker** профиль задаётся через `mssql-conf`:

```bash
docker exec <имя_контейнера_sql1> /opt/mssql/bin/mssql-conf set sqlagent.databasemailprofile DefaultMailProfile
docker restart <имя_контейнера_sql1>
```

Имя должно совпадать с `@profile_name` из шага 2.3. После изменения контейнер нужно **перезапустить**.

Проверить что профиль применён можно так:

```bash
docker exec <имя_контейнера_sql1> cat /var/opt/mssql/mssql.conf
```

Должно содержать:

```
[sqlagent]
enabled = true
databasemailprofile = DefaultMailProfile
```

```sql
-- Дополнительно: сохранять копии исходящих писем агента (по желанию)
EXEC msdb.dbo.sp_set_sqlagent_properties
    @email_save_in_sent_folder = 1;
```

---

## Шаг 4. Создание Оператора

**Operator** — это именованный получатель уведомлений (человек или группа).

```sql
USE msdb;
GO

-- Создаём оператора
EXEC sp_add_operator
    @name                = 'DBATeam',
    @enabled             = 1,
    @email_address       = 'admin@test.local',
    @weekday_pager_start_time = 090000,
    @weekday_pager_end_time   = 180000;

-- Проверяем что создался
SELECT name, email_address, enabled
FROM msdb.dbo.sysoperators;
```

---

## Шаг 5. Создание БД для работы

Выполни `sql/schema.sql` и `sql/data.sql` чтобы создать базу `ProjectDB_Lab7` и заполнить её данными. Проверь:

```sql
USE ProjectDB_Lab7;
SELECT * FROM categories;
```

---

## Шаг 6. Extended Events Session для дедлоков

**Extended Events (XEvents)** — система трассировки событий SQL Server. Мы создадим сессию, которая будет слушать событие `xml_deadlock_report` и записывать XML-граф дедлока в файл `.xel`.

```sql
USE master;
GO

-- Удаляем сессию если существует (для переделки)
IF EXISTS (SELECT 1 FROM sys.server_event_sessions WHERE name = 'DeadlockCapture')
BEGIN
    DROP EVENT SESSION DeadlockCapture ON SERVER;
END
GO

-- Создаём сессию Extended Events
CREATE EVENT SESSION DeadlockCapture ON SERVER

-- Событие: xml_deadlock_report — SQL Server генерирует его при каждом дедлоке.
-- Содержит граф с участниками, ресурсами и жертвой.
ADD EVENT sqlserver.xml_deadlock_report

-- Target: file — записывать события в .xel файл
-- /var/opt/mssql/xel/ смонтирован в ./volumes/shared/xel/ на хосте
ADD TARGET package0.event_file (
    SET filename            = N'/var/opt/mssql/xel/deadlocks.xel',
        max_file_size       = 10,   -- МБ на файл
        max_rollover_files  = 5     -- хранить не более 5 файлов
)

WITH (
    MAX_DISPATCH_LATENCY = 5 SECONDS,  -- сбрасывать в файл каждые 5 сек
    STARTUP_STATE = ON                 -- автозапуск после рестарта SQL Server
);
GO

-- Запускаем сессию
ALTER EVENT SESSION DeadlockCapture ON SERVER STATE = START;
GO

-- Проверяем что сессия запущена (в dm_xe_sessions только активные сессии)
SELECT name, create_time
FROM sys.dm_xe_sessions
WHERE name = 'DeadlockCapture';
```

> **Важно:** `STARTUP_STATE = ON` — без этого сессия не переживёт рестарт контейнера и дедлоки перестанут записываться в XEL.

---

## Шаг 7. SQL Agent Job для отправки email о дедлоках

На Linux AlertEngine отключён (см. введение), поэтому используем SQL Agent Job, который каждые 30 секунд проверяет XEL на новые дедлоки и шлёт письмо.

### 7.1 Таблица-трекер

Чтобы не отправлять повторные уведомления, храним время последнего обработанного события:

```sql
USE ProjectDB_Lab7;
GO

IF OBJECT_ID('dbo.deadlock_tracker', 'U') IS NOT NULL DROP TABLE dbo.deadlock_tracker;
CREATE TABLE dbo.deadlock_tracker (
    last_event_time datetime2 NOT NULL
);
INSERT INTO dbo.deadlock_tracker (last_event_time) VALUES ('2000-01-01');
```

### 7.2 Создание джоба

```sql
USE msdb;
GO

-- Удаляем если уже есть
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = 'Deadlock Email Notifier')
    EXEC sp_delete_job @job_name = 'Deadlock Email Notifier', @delete_unused_schedule = 1;

-- Создаём джоб
EXEC sp_add_job
    @job_name = 'Deadlock Email Notifier',
    @enabled = 1,
    @description = 'Polls XEL for new deadlock events and sends email notification',
    @owner_login_name = 'sa',
    @notify_level_email = 0;

-- Шаг: проверить XEL и отправить письмо
EXEC sp_add_jobstep
    @job_name = 'Deadlock Email Notifier',
    @step_name = 'Check XEL and send mail',
    @step_id = 1,
    @subsystem = 'TSQL',
    @database_name = 'ProjectDB_Lab7',
    @command = N'
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;

DECLARE @last datetime2, @new_count int, @body nvarchar(max), @latest datetime2;

SELECT @last = last_event_time FROM dbo.deadlock_tracker;

-- Считаем новые дедлоки из XEL
SELECT @new_count = COUNT(*), @latest = MAX(event_time)
FROM (
    SELECT xdr.value(''@timestamp'', ''datetime2'') AS event_time
    FROM (
        SELECT CAST(event_data AS XML) AS event_data
        FROM sys.fn_xe_file_target_read_file(
            ''/var/opt/mssql/xel/deadlocks*.xel'', NULL, NULL, NULL)
    ) d
    CROSS APPLY event_data.nodes(''event'') AS X(xdr)
    WHERE xdr.value(''@name'', ''varchar(50)'') = ''xml_deadlock_report''
      AND xdr.value(''@timestamp'', ''datetime2'') > @last
) t;

IF @new_count > 0
BEGIN
    SET @body = ''Detected '' + CAST(@new_count AS varchar(10))
        + '' new deadlock(s) in ProjectDB_Lab7 since ''
        + CONVERT(varchar(30), @last, 120)
        + ''. Check XEL files or sys.dm_xe_session_targets for details.'';

    EXEC msdb.dbo.sp_send_dbmail
        @profile_name = ''DefaultMailProfile'',
        @recipients   = ''admin@test.local'',
        @subject      = ''Deadlock detected in ProjectDB_Lab7'',
        @body         = @body;

    UPDATE dbo.deadlock_tracker SET last_event_time = @latest;
END
',
    @on_success_action = 1;

-- Расписание: каждые 30 секунд
EXEC sp_add_jobschedule
    @job_name = 'Deadlock Email Notifier',
    @name = 'Every 30 seconds',
    @freq_type = 4,            -- daily
    @freq_interval = 1,
    @freq_subday_type = 2,     -- seconds
    @freq_subday_interval = 30,
    @active_start_time = 0;

-- Привязать к серверу
EXEC sp_add_jobserver
    @job_name = 'Deadlock Email Notifier',
    @server_name = '(LOCAL)';
```

### 7.3 Проверить что джоб работает

```sql
-- Последние запуски джоба
SELECT TOP 5
    j.name,
    h.run_status,   -- 1 = succeeded
    h.run_date,
    h.run_time,
    LEFT(h.message, 200) AS msg
FROM msdb.dbo.sysjobhistory h
JOIN msdb.dbo.sysjobs j ON j.job_id = h.job_id
WHERE j.name = 'Deadlock Email Notifier'
ORDER BY h.instance_id DESC;
```

---

## Шаг 8. Симуляция дедлока

Дедлок возникает когда:

- Сессия A блокирует ресурс X и ждёт ресурс Y
- Сессия B блокирует ресурс Y и ждёт ресурс X

Здесь ресурсы — **две разные строки** в таблице `accounts` (блокировки по ключу). Идентификаторы ниже взяты из `data.sql` после загрузки сида (первые два счёта разных пользователей).

Нужны **две параллельные клиентские сессии** через `sqlcmd` в двух терминалах.

### Подготовка

```sql
-- Выполни один раз перед симуляцией
USE ProjectDB_Lab7;
GO

SELECT id, user_id, name, currency, balance
FROM accounts
WHERE id IN (
    '44b0715a-084c-4c5d-aa2b-bc6553acdf61',  -- user 100000000
    '9575b78c-8f47-4b82-9480-f64c060a0939'   -- user 100000001
);
```

Если строк нет — выполни `schema.sql` и `data.sql` (шаг 5).

> **Важно:** убедись что нет зависших транзакций от предыдущих попыток (например, из DBeaver). Проверь: `SELECT session_id, open_transaction_count, program_name FROM sys.dm_exec_sessions WHERE open_transaction_count > 0 AND session_id > 50;`. Если есть — закрой их через `KILL <session_id>;`, иначе вместо дедлока обе сессии будут просто висеть, ожидая старую транзакцию.

### Запуск: два терминала с `sqlcmd`

В репозитории лежат готовые скрипты:

- `sql/deadlock_session1.sql` — сначала счёт A, потом B
- `sql/deadlock_session2.sql` — сначала B, потом A

**Терминал 1** — запусти первую сессию (она сделает первый `UPDATE`, затем **10 секунд** `WAITFOR`):

```bash
SQLCMDPASSWORD='YourStrongPassw0rd!' sqlcmd -S localhost,14331 -U sa -C -i sql/deadlock_session1.sql
```

**Терминал 2** — сразу после старта первой команды (в течение 10 секунд):

```bash
SQLCMDPASSWORD='YourStrongPassw0rd!' sqlcmd -S localhost,14331 -U sa -C -i sql/deadlock_session2.sql
```

Одна из сессий выведет сообщение об ошибке **1205** (deadlock victim) и откатит транзакцию; вторая завершит `COMMIT`.

---

## Шаг 9. Проверка результатов

### 9.1 Посмотреть письмо

Подожди ~30 секунд (интервал джоба) и открой **[http://localhost:8025](http://localhost:8025)** — в MailHog должно быть письмо о дедлоке.

### 9.2 Проверить статус отправки писем

```sql
SELECT TOP 10
    sent_status,
    recipients,
    subject,
    sent_date
FROM msdb.dbo.sysmail_allitems
ORDER BY send_request_date DESC;
```

### 9.3 Прочитать XML-отчёт из XEL файла

```sql
-- Читаем события из .xel файла
SELECT
    xdr.value('@timestamp', 'datetime2')       AS event_time,
    xdr.value('(data[@name="xml_report"]/value)[1]', 'nvarchar(max)') AS deadlock_xml
FROM (
    SELECT CAST(event_data AS XML) AS event_data
    FROM sys.fn_xe_file_target_read_file(
        '/var/opt/mssql/xel/deadlocks*.xel',
        NULL, NULL, NULL
    )
) AS data
CROSS APPLY event_data.nodes('event') AS XEventData(xdr)
WHERE xdr.value('@name', 'varchar(50)') = 'xml_deadlock_report';
```

### 9.4 Проверить историю джоба

```sql
-- Последние запуски джоба и статус
SELECT TOP 10
    j.name,
    h.run_status,
    h.run_date,
    h.run_time,
    LEFT(h.message, 200) AS msg
FROM msdb.dbo.sysjobhistory h
JOIN msdb.dbo.sysjobs j ON j.job_id = h.job_id
WHERE j.name = 'Deadlock Email Notifier'
ORDER BY h.instance_id DESC;
```

---

## Шаг 10. Проверочные запросы для отчёта

```sql
-- 1. Состояние Extended Events сессии (в dm_xe_sessions только активные сессии)
SELECT name, create_time
FROM sys.dm_xe_sessions
WHERE name = 'DeadlockCapture';

-- 2. Целевые файлы сессии (куда пишем)
SELECT
    s.name AS session_name,
    t.target_name,
    t.execution_count,
    CAST(t.target_data AS XML) AS file_info
FROM sys.dm_xe_session_targets t
JOIN sys.dm_xe_sessions s ON t.event_session_address = s.address
WHERE s.name = 'DeadlockCapture';

-- 3. SQL Agent Job
SELECT j.name, j.enabled, j.description
FROM msdb.dbo.sysjobs j
WHERE j.name = 'Deadlock Email Notifier';

-- 4. Операторы
SELECT name, email_address, enabled
FROM msdb.dbo.sysoperators;

-- 5. Database Mail — последние письма
SELECT TOP 10
    send_request_date,
    sent_date,
    sent_status,
    recipients,
    subject
FROM msdb.dbo.sysmail_allitems
ORDER BY send_request_date DESC;

-- 6. Трекер дедлоков (время последнего обработанного события)
SELECT last_event_time FROM ProjectDB_Lab7.dbo.deadlock_tracker;
```

---

## Быстрый чеклист


| #   | Что сделано                     | Как проверить                                              |
| --- | ------------------------------- | ---------------------------------------------------------- |
| 1   | Docker + MailHog запущены       | `docker compose ps`                                        |
| 2   | Database Mail настроен          | Тестовое письмо в MailHog (шаг 2.4)                        |
| 3   | Агент Mail Profile настроен     | `cat /var/opt/mssql/mssql.conf` в контейнере               |
| 4   | Оператор создан                 | `SELECT * FROM msdb.dbo.sysoperators`                      |
| 5   | XEvents сессия запущена         | `SELECT * FROM sys.dm_xe_sessions`                         |
| 6   | SQL Agent Job создан и работает | `SELECT * FROM msdb.dbo.sysjobs`                           |
| 7   | Дедлок сымитирован              | Одна сессия получила ошибку 1205                           |
| 8   | Письмо пришло                   | MailHog UI: [http://localhost:8025](http://localhost:8025) |
| 9   | .xel файл создан                | Запрос из шага 9.3 возвращает строки                       |


---

## Контрольные вопросы (краткие ответы)

**1. Почему дедлок — не просто блокировка?**
Обычная блокировка разрешается — одна сессия ждёт другую и продолжает. Дедлок — круговое ожидание: A ждёт B, B ждёт A. Без внешнего вмешательства это никогда не разрешится. SQL Server обнаруживает цикл и принудительно откатывает одну транзакцию (жертву) с ошибкой 1205. Жертва выбирается по минимальной стоимости отката.

**2. Что даёт xml_deadlock_report?**
XML-граф с полной информацией: какие транзакции участвовали, какие ресурсы (таблицы, строки) они держали и ждали, кто стал жертвой, какие запросы выполнялись. На основе этого можно найти и устранить причину дедлока.

**3. Как снизить вероятность дедлоков?**

- Обращаться к строкам (таблицам) всегда в одном порядке — например, везде сначала счёт с меньшим `id`, потом с большим
- Делать транзакции короткими
- Использовать индексы (меньше строк блокируется)
- Использовать уровень изоляции `READ COMMITTED SNAPSHOT` (RCSI) — читатели не блокируют писателей

**4. Почему на Linux не работают SQL Agent Alerts?**
SQL Agent AlertEngine на Windows мониторит Windows Event Log. На Linux этого механизма нет, поэтому AlertEngine отключён (`[375] Warning: The AlertEngine engine has been disabled`). Это официальное ограничение SQL Server на Linux. Обходной путь — SQL Agent Job, который периодически проверяет Extended Events файлы и отправляет уведомления через Database Mail.
[https://learn.microsoft.com/en-us/sql/linux/sql-server-linux-editions-and-components-2022?view=sql-server-ver17](https://learn.microsoft.com/en-us/sql/linux/sql-server-linux-editions-and-components-2022?view=sql-server-ver17)
