-- ============================================================
-- Lab 7: Deadlocks, Alerts, Extended Events
-- Database: LibDB
-- Table for deadlock: Users
-- ============================================================

-- Step 1: Check SQL Server Agent status
SELECT
    dss.status,
    dss.status_desc
FROM sys.dm_server_services dss
WHERE dss.servicename LIKE 'SQL Server Agent%';

GO

-- ============================================================
-- Step 2: Enable Database Mail
-- ============================================================

EXEC sp_configure 'show advanced options', 1;
RECONFIGURE;

EXEC sp_configure 'Database Mail XPs', 1;
RECONFIGURE;

GO

-- Create Mail Account for MailHog
EXEC msdb.dbo.sysmail_add_account_sp
    @account_name        = 'MailHogAccount',
    @email_address       = 'sqlserver@local.test',
    @display_name        = 'SQL Server Notifications',
    @mailserver_name     = 'mailhog',
    @port                = 1025,
    @enable_ssl          = 0,
    @username            = '',
    @password            = '';

GO

-- Create Mail Profile
EXEC msdb.dbo.sysmail_add_profile_sp
    @profile_name = 'DefaultMailProfile',
    @description  = 'Default profile for alerts';

EXEC msdb.dbo.sysmail_add_profileaccount_sp
    @profile_name  = 'DefaultMailProfile',
    @account_name  = 'MailHogAccount',
    @sequence_number = 1;

EXEC msdb.dbo.sysmail_add_principalprofile_sp
    @profile_name  = 'DefaultMailProfile',
    @principal_name = 'public',
    @is_default    = 1;

GO

-- Test Database Mail
EXEC msdb.dbo.sp_send_dbmail
    @profile_name = 'DefaultMailProfile',
    @recipients   = 'admin@test.local',
    @subject      = 'Test from SQL Server',
    @body         = 'Database Mail is working!';

GO

-- Check mail status
SELECT TOP 10
    sent_status,
    subject,
    sent_date,
    send_request_date
FROM msdb.dbo.sysmail_sentitems
ORDER BY sent_date DESC;

SELECT TOP 10 *
FROM msdb.dbo.sysmail_log
ORDER BY log_date DESC;

GO


-- ============================================================
-- Step 3: Configure SQL Agent Mail Profile (Linux/Docker)
-- ============================================================

EXEC msdb.dbo.sp_set_sqlagent_properties
    @email_save_in_sent_folder = 1;

GO

-- ============================================================
-- Step 4: Create Operator
-- ============================================================

USE msdb;

EXEC sp_add_operator
    @name                = 'DBATeam',
    @enabled             = 1,
    @email_address       = 'admin@test.local',
    @weekday_pager_start_time = 090000,
    @weekday_pager_end_time   = 180000;

SELECT name, email_address, enabled
FROM msdb.dbo.sysoperators;

GO


-- Проверить, что профиль создан
EXEC msdb.dbo.sysmail_help_profile_sp;

-- Проверить, что аккаунт привязан к профилю
EXEC msdb.dbo.sysmail_help_profileaccount_sp;

-- Проверить, что профиль доступен public
SELECT * FROM msdb.dbo.sysmail_principalprofile;

-- Узнать, настроен ли почтовый профиль для агента
SELECT 
    name,
    value_in_use 
FROM sys.configurations 
WHERE name = 'Database Mail XPs';

-- Проверить свойства агента
EXEC msdb.dbo.sp_help_operator @operator_name = N'DBATeam';


EXEC msdb.dbo.sp_send_dbmail
    @profile_name = 'DefaultMailProfile',
    @recipients   = 'admin@test.local',
    @subject      = 'Test from SQL Server',
    @body         = 'Database Mail is working!';

-- Проверить, отправилось ли письмо
SELECT TOP 5 
    send_request_date,
    sent_date,
    sent_status,
    recipients,
    subject
FROM msdb.dbo.sysmail_allitems
ORDER BY send_request_date DESC;

--- addon

EXEC msdb.dbo.sysmail_add_account_sp
    @account_name    = 'GmailAccount',
    @email_address   = 'gicurij78@gmail.com',
    @display_name    = 'SQL Server DB Mail',
    @mailserver_name = 'smtp.gmail.com',
    @port            = 587,
    @enable_ssl      = 1,
    @username        = 'gicurij78@gmail.com',
    @password        = 'fxck jyuy lfyy xwkx';

EXEC msdb.dbo.sysmail_add_profile_sp
    @profile_name = 'GmailProfile',
    @description  = 'Profile for Gmail SMTP';

EXEC msdb.dbo.sysmail_add_profileaccount_sp
    @profile_name    = 'GmailProfile',
    @account_name    = 'GmailAccount',
    @sequence_number = 1;

EXEC msdb.dbo.sysmail_add_principalprofile_sp
    @profile_name   = 'GmailProfile',
    @principal_name = 'public',
    @is_default     = 0;

EXEC msdb.dbo.sp_send_dbmail
    @profile_name = 'GmailProfile',
    @recipients   = 'hichyurii99@gmail.com',
    @subject      = 'SQL Server DB Mail',
    @body         = 'Sent through Gmail!';


-- ============================================================
-- Step 5: Create Extended Events Session for Deadlocks
-- ============================================================

USE master;

IF EXISTS (SELECT 1 FROM sys.server_event_sessions WHERE name = 'DeadlockCapture')
BEGIN
    DROP EVENT SESSION DeadlockCapture ON SERVER;
END
GO

CREATE EVENT SESSION DeadlockCapture ON SERVER
ADD EVENT sqlserver.xml_deadlock_report
ADD TARGET package0.event_file (
    SET filename            = N'/var/opt/mssql/xel/deadlocks.xel',
        max_file_size       = 10,
        max_rollover_files  = 5
)
WITH (
    MAX_DISPATCH_LATENCY = 5 SECONDS,
    STARTUP_STATE = ON
);

ALTER EVENT SESSION DeadlockCapture ON SERVER STATE = START;

SELECT name, create_time
FROM sys.dm_xe_sessions
WHERE name = 'DeadlockCapture';

GO

-- ============================================================
-- Step 6: Create deadlock_tracker table
-- ============================================================

USE LibDB;

IF OBJECT_ID('dbo.deadlock_tracker', 'U') IS NOT NULL
    DROP TABLE dbo.deadlock_tracker;

CREATE TABLE dbo.deadlock_tracker (
    last_event_time datetime2 NOT NULL
);

INSERT INTO dbo.deadlock_tracker (last_event_time) VALUES ('2000-01-01');

GO

-- ============================================================
-- Step 7: Create SQL Agent Job for deadlock notifications
-- ============================================================

USE msdb;

IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = 'Deadlock Email Notifier')
    EXEC sp_delete_job @job_name = 'Deadlock Email Notifier', @delete_unused_schedule = 1;

EXEC sp_add_job
    @job_name = 'Deadlock Email Notifier',
    @enabled = 1,
    @description = 'Polls XEL for new deadlock events and sends email notification',
    @owner_login_name = 'sa',
    @notify_level_email = 0;

EXEC sp_add_jobstep
    @job_name = 'Deadlock Email Notifier',
    @step_name = 'Check XEL and send mail',
    @step_id = 1,
    @subsystem = 'TSQL',
    @database_name = 'LibDB',
    @command = N'
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;

DECLARE @last datetime2, @new_count int, @body nvarchar(max), @latest datetime2;

SELECT @last = last_event_time FROM dbo.deadlock_tracker;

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
        + '' new deadlock(s) in LibDB since ''
        + CONVERT(varchar(30), @last, 120)
        + ''. Check XEL files or sys.dm_xe_session_targets for details.'';

    EXEC msdb.dbo.sp_send_dbmail
        @profile_name = ''DefaultMailProfile'',
        @recipients   = ''admin@test.local'',
        @subject      = ''Deadlock detected in LibDB'',
        @body         = @body;

    UPDATE dbo.deadlock_tracker SET last_event_time = @latest;
END
',
    @on_success_action = 3;


EXEC sp_add_jobstep
    @job_name   = 'Deadlock Email Notifier',
    @step_name = 'Send to Gmail',
    @step_id    = 2,
    @subsystem = 'TSQL',
    @database_name = 'LibDB',
    @command    = N'
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;

DECLARE @last datetime2, @new_count int, @body nvarchar(max);

-- Используем last_event_time ДО первого шага (через отдельную переменную)
-- Но проще: отправляем письмо ВСЕГДА, если первый шаг что-то нашёл
-- Для этого передаём информацию через таблицу или просто проверяем наличие новых событий

-- Вариант 1: Проверяем XEL за последние 5 секунд (проще и надёжнее)
SELECT @new_count = COUNT(*)
FROM (
    SELECT xdr.value(''@timestamp'', ''datetime2'') AS event_time
    FROM (
        SELECT CAST(event_data AS XML) AS event_data
        FROM sys.fn_xe_file_target_read_file(
            ''/var/opt/mssql/xel/deadlocks*.xel'', NULL, NULL, NULL)
    ) d
    CROSS APPLY event_data.nodes(''event'') AS X(xdr)
    WHERE xdr.value(''@name'', ''varchar(50)'') = ''xml_deadlock_report''
      AND xdr.value(''@timestamp'', ''datetime2'') > DATEADD(SECOND, -10, GETDATE())
) t;

IF @new_count > 0
BEGIN
    SET @body = ''Detected '' + CAST(@new_count AS varchar(10))
        + '' new deadlock(s) in LibDB (Gmail notification)''
        + ''. Check XEL files for details.'';

    EXEC msdb.dbo.sp_send_dbmail
        @profile_name = ''GmailProfile'',
        @recipients   = ''hichyurii99@gmail.com'',
        @subject      = ''Deadlock detected in LibDB (Gmail)'',
        @body         = @body;
END
',
    @on_success_action = 1;

-----------



EXEC sp_add_jobschedule
    @job_name = 'Deadlock Email Notifier',
    @name = 'Every 30 seconds',
    @freq_type = 4,
    @freq_interval = 1,
    @freq_subday_type = 2,
    @freq_subday_interval = 30,
    @active_start_time = 0;

EXEC sp_add_jobserver
    @job_name = 'Deadlock Email Notifier',
    @server_name = '(LOCAL)';

GO



-- Check job status
SELECT TOP 5
    j.name,
    h.run_status,
    h.run_date,
    h.run_time,
    LEFT(h.message, 200) AS msg
FROM msdb.dbo.sysjobhistory h
JOIN msdb.dbo.sysjobs j ON j.job_id = h.job_id
WHERE j.name = 'Deadlock Email Notifier'
ORDER BY h.instance_id DESC;

GO

-- ============================================================
-- Verification Queries
-- ============================================================

-- 1. XE Session status
SELECT name, create_time
FROM sys.dm_xe_sessions
WHERE name = 'DeadlockCapture';

-- 2. XE session targets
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

-- 4. Operators
SELECT name, email_address, enabled
FROM msdb.dbo.sysoperators;

-- 5. Database Mail - recent emails
SELECT TOP 10
    send_request_date,
    sent_date,
    sent_status,
    recipients,
    subject
FROM msdb.dbo.sysmail_allitems
ORDER BY send_request_date DESC;

-- 6. Deadlock tracker
SELECT last_event_time FROM LibDB.dbo.deadlock_tracker;

-- 7. Read deadlock events from XEL
SELECT
    xdr.value('@timestamp', 'datetime2') AS event_time,
    xdr.value('(data[@name="xml_report"]/value)[1]', 'nvarchar(max)') AS deadlock_xml
FROM (
    SELECT CAST(event_data AS XML) AS event_data
    FROM sys.fn_xe_file_target_read_file('/var/opt/mssql/xel/deadlocks*.xel', NULL, NULL, NULL)
) AS data
CROSS APPLY event_data.nodes('event') AS XEventData(xdr)
WHERE xdr.value('@name', 'varchar(50)') = 'xml_deadlock_report';