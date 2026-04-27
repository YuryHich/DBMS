-- ============================================================
-- Log Shipping: запуск настройки между sql1 (primary) и sql2 (secondary)
-- ============================================================

-- Параметры
DECLARE 
    @PRIMARY NVARCHAR(128) = N'sql1',
    @SECONDARY NVARCHAR(128) = N'sql2',
    @DB NVARCHAR(128) = N'LibDB',
    @SA NVARCHAR(128) = N'YourStrongPassw0rd!',
    @BACKUP_DIR NVARCHAR(500) = N'/var/opt/mssql/backup',
    @FULLBAK NVARCHAR(128) = N'LibDB_full.bak',
    @SCHED_MIN INT = 1,
    @RETAIN INT = 4320;

DECLARE 
    @JOB_BACKUP NVARCHAR(128) = N'LSBackup_LibDB',
    @JOB_COPY NVARCHAR(128) = N'LSCopy_sql1_LibDB',
    @JOB_RESTORE NVARCHAR(128) = N'LSRestore_sql1_LibDB',
    @SCHED_BACKUP NVARCHAR(128) = N'LSBackup_Every' + CAST(@SCHED_MIN AS NVARCHAR) + 'Min_LibDB',
    @SCHED_COPY NVARCHAR(128) = N'LSCopy_Every' + CAST(@SCHED_MIN AS NVARCHAR) + 'Min_LibDB',
    @SCHED_RESTORE NVARCHAR(128) = N'LSRestore_Every' + CAST(@SCHED_MIN AS NVARCHAR) + 'Min_LibDB';

PRINT '=== Настройка Log Shipping: ' + @DB + ' ===';

-- ====== PRIMARY (sql1) ======
PRINT '>>> PRIMARY: установка RECOVERY FULL и полный бэкап';
EXEC(N'
ALTER DATABASE [' + @DB + N'] SET RECOVERY FULL;
BACKUP DATABASE [' + @DB + N']
TO DISK = N''' + @BACKUP_DIR + N'/' + @FULLBAK + N'''
WITH FORMAT, INIT, NAME = N''LibDB Full Backup'';
');

PRINT '>>> PRIMARY: добавление primary database';
DECLARE @id UNIQUEIDENTIFIER;
EXEC master.dbo.sp_add_log_shipping_primary_database
  @database = @DB,
  @backup_directory = @BACKUP_DIR,
  @backup_share = @BACKUP_DIR,
  @backup_job_name = @JOB_BACKUP,
  @backup_retention_period = @RETAIN,
  @backup_threshold = 60,
  @threshold_alert_enabled = 1,
  @history_retention_period = 5760,
  @backup_compression = 2,
  @primary_id = @id OUTPUT;

PRINT '>>> PRIMARY: расписание backup каждые ' + CAST(@SCHED_MIN AS VARCHAR) + ' мин';
IF NOT EXISTS (SELECT 1 FROM msdb.dbo.sysschedules WHERE name = @SCHED_BACKUP)
    EXEC msdb.dbo.sp_add_schedule
        @schedule_name = @SCHED_BACKUP,
        @freq_type = 4,
        @freq_interval = 1,
        @freq_subday_type = 4,
        @freq_subday_interval = @SCHED_MIN,
        @active_start_time = 0;

IF NOT EXISTS (
    SELECT 1 FROM msdb.dbo.sysjobschedules js
    JOIN msdb.dbo.sysjobs j ON j.job_id = js.job_id
    JOIN msdb.dbo.sysschedules s ON s.schedule_id = js.schedule_id
    WHERE j.name = @JOB_BACKUP AND s.name = @SCHED_BACKUP)
    EXEC msdb.dbo.sp_attach_schedule @job_name = @JOB_BACKUP, @schedule_name = @SCHED_BACKUP;

EXEC msdb.dbo.sp_update_job @job_name = @JOB_BACKUP, @enabled = 1;

PRINT '>>> PRIMARY: LS настроен';
GO