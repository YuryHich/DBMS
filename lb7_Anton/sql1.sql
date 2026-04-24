SELECT
    dss.status,
    dss.status_desc
FROM sys.dm_server_services dss
WHERE dss.servicename LIKE 'SQL Server Agent%';

---

EXEC sp_configure 'show advanced options', 1;
RECONFIGURE;

EXEC sp_configure 'Database Mail XPs', 1;
RECONFIGURE;

EXEC msdb.dbo.sysmail_add_account_sp
    @account_name        = 'MailHogAccount',
    @email_address       = 'sqlserver@local.test',
    @display_name        = 'SQL Server Notifications',
    @mailserver_name     = 'mailhog',
    @port                = 1025,
    @enable_ssl          = 0,
    @username            = '',
    @password            = '';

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

EXEC msdb.dbo.sp_send_dbmail
    @profile_name = 'DefaultMailProfile',
    @recipients   = 'admin@test.local',
    @subject      = 'Test from SQL Server',
    @body         = 'Database Mail is working!';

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


--- addon

EXEC msdb.dbo.sysmail_add_account_sp
    @account_name    = 'GmailAccount',
    @email_address   = 'antonk3344@gmail.com',
    @display_name    = 'SQL Server via Gmail',
    @mailserver_name = 'smtp.gmail.com',
    @port            = 587,
    @enable_ssl      = 1,
    @username        = 'antonk3344@gmail.com',
    @password        = 'bsts ipdk rxsp qcqq';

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
    @recipients   = 'anton.knapp.work@gmail.com',
    @subject      = 'Test via Gmail SMTP',
    @body         = 'Sent through Gmail!';


USE msdb;

EXEC sp_update_jobstep
    @job_name   = 'Deadlock Email Notifier',
    @step_id    = 1,
    @command    = N'
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;

DECLARE @last datetime2, @new_count int, @body nvarchar(max), @latest datetime2;

SELECT @last = last_event_time FROM ProjectDB_Lab7.dbo.deadlock_tracker;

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
        @profile_name = ''GmailProfile'',
        @recipients   = ''r.shabanovich@bsuir.by'',
        @subject      = ''Deadlock detected in ProjectDB_Lab7'',
        @body         = @body;

    UPDATE ProjectDB_Lab7.dbo.deadlock_tracker SET last_event_time = @latest;
END
';

-----------


EXEC msdb.dbo.sp_set_sqlagent_properties
    @email_save_in_sent_folder = 1;

USE msdb;

EXEC sp_add_operator
    @name                = 'DBATeam',
    @enabled             = 1,
    @email_address       = 'admin@test.local',
    @weekday_pager_start_time = 090000,
    @weekday_pager_end_time   = 180000;

SELECT name, email_address, enabled
FROM msdb.dbo.sysoperators;


------------------


USE ProjectDB_Lab7;
SELECT * from categories;


------------------


USE msdb;

EXEC sp_add_alert
    @name               = 'Deadlock Alert 1205',
    @message_id         = 1205,
    @severity           = 0,
    @enabled            = 1,
    @delay_between_responses = 0,
    @include_event_description_in = 1,
    @database_name      = 'ProjectDB_Lab7',
    @notification_message = 'Deadlock detected in ProjectDB_Lab7!';

EXEC sp_add_notification
    @alert_name    = 'Deadlock Alert 1205',
    @operator_name = 'DBATeam',
    @notification_method = 1;

EXEC sp_add_alert
    @name               = 'Deadlock Alert 3980',
    @message_id         = 3980,
    @severity           = 0,
    @enabled            = 1,
    @delay_between_responses = 0,
    @include_event_description_in = 1,
    @notification_message = 'Scheduling conflict detected in ProjectDB_Lab7!';

EXEC sp_add_notification
    @alert_name    = 'Deadlock Alert 3980',
    @operator_name = 'DBATeam',
    @notification_method = 1;

SELECT name, message_id, enabled, occurrence_count, last_occurrence_date
FROM msdb.dbo.sysalerts
WHERE name LIKE 'Deadlock%';


----------------


USE master;

CREATE EVENT SESSION DeadlockCapture ON SERVER
ADD EVENT sqlserver.xml_deadlock_report
ADD TARGET package0.event_file (
    SET filename            = N'/var/opt/mssql/xel/deadlocks.xel',
        max_file_size       = 10,
        max_rollover_files  = 5
)
WITH (
    MAX_DISPATCH_LATENCY = 5 SECONDS
);

ALTER EVENT SESSION DeadlockCapture ON SERVER STATE = START;

SELECT name, create_time
FROM sys.dm_xe_sessions
WHERE name = 'DeadlockCapture';


--------------


USE ProjectDB_Lab7;

BEGIN TRANSACTION;

UPDATE accounts
SET updated_at = SYSDATETIMEOFFSET()
WHERE id = '44b0715a-084c-4c5d-aa2b-bc6553acdf61';

WAITFOR DELAY '00:00:10';

UPDATE accounts
SET updated_at = SYSDATETIMEOFFSET()
WHERE id = '9575b78c-8f47-4b82-9480-f64c060a0939';


---------

CREATE TABLE dbo.deadlock_tracker (
    last_event_time datetime2 NOT NULL
);
INSERT INTO dbo.deadlock_tracker (last_event_time) VALUES ('2000-01-01');

USE msdb;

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
    @database_name = 'ProjectDB_Lab7',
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


SELECT                                                                           
      xdr.value('@timestamp', 'datetime2') AS event_time,                        
      xdr.value('(data[@name="xml_report"]/value)[1]', 'nvarchar(max)') AS
  deadlock_xml                                                                     
  FROM (
      SELECT CAST(event_data AS XML) AS event_data                                 
      FROM sys.fn_xe_file_target_read_file('/var/opt/mssql/xel/deadlocks*.xel',    
  NULL, NULL, NULL)                            
  ) AS data                                                                        
  CROSS APPLY event_data.nodes('event') AS XEventData(xdr)                         
  WHERE xdr.value('@name', 'varchar(50)') = 'xml_deadlock_report';


