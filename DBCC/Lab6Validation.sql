USE msdb;
SELECT 
    j.name AS JobName,
    CASE j.enabled WHEN 1 THEN 'Yes' ELSE 'No' END AS Enabled,
    js.step_name AS FirstStep,
    j.date_created
FROM sysjobs j
LEFT JOIN sysjobsteps js ON j.job_id = js.job_id AND js.step_id = 1
WHERE j.name IN ('Backup_Full_LibDB', 'Backup_Diff_LibDB', 'Backup_Log_LibDB', 
                 'Backup_SystemDatabases', 'Integrity_Check_LibDB', 'Index_Maintenance_LibDB')
ORDER BY j.name;

EXEC msdb.dbo.sp_start_job @job_name = 'Backup_SystemDatabases';
EXEC msdb.dbo.sp_start_job @job_name = 'Backup_Full_LibDB';
EXEC msdb.dbo.sp_start_job @job_name = 'Backup_Diff_LibDB';
EXEC msdb.dbo.sp_start_job @job_name = 'Backup_Log_LibDB';
EXEC msdb.dbo.sp_start_job @job_name = 'Integrity_Check_LibDB';
EXEC msdb.dbo.sp_start_job @job_name = 'Index_Maintenance_LibDB';

SELECT name, recovery_model_desc FROM sys.databases WHERE name = 'LibDB';

ALTER DATABASE [LibDB] SET RECOVERY FULL;
GO

SELECT 
    j.name AS JobName,
    CONVERT(DATETIME, CONVERT(VARCHAR, h.run_date)) + 
        CONVERT(DATETIME, STUFF(STUFF(RIGHT('000000' + CONVERT(VARCHAR, h.run_time), 6), 3, 0, ':'), 6, 0, ':')) AS RunDateTime,
    CASE h.run_status
        WHEN 0 THEN 'Failed'
        WHEN 1 THEN 'Succeeded'
        WHEN 2 THEN 'Retry'
        WHEN 3 THEN 'Canceled'
    END AS Status,
    h.message
FROM msdb.dbo.sysjobhistory h
JOIN msdb.dbo.sysjobs j ON h.job_id = j.job_id
WHERE h.step_id = 0
    AND j.name IN ('Backup_Full_LibDB', 'Backup_Diff_LibDB', 'Backup_Log_LibDB', 
                   'Backup_SystemDatabases', 'Integrity_Check_LibDB', 'Index_Maintenance_LibDB')
ORDER BY h.run_date DESC, h.run_time DESC;