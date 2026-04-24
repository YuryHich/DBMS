-- Общая информация о LS конфигурации
SELECT * FROM msdb.dbo.log_shipping_primary_databases;
SELECT * FROM msdb.dbo.log_shipping_secondary_databases;

-- Статус последнего бэкапа (primary)
SELECT 
    primary_database,
    last_backup_file,
    last_backup_date,
    last_backup_date_utc
FROM msdb.dbo.log_shipping_primary_databases;

-- История бэкапов (primary)
SELECT TOP 5 
    job_id,
    message,
    run_date,
    run_time
FROM msdb.dbo.sysjobhistory 
WHERE job_id IN (
    SELECT backup_job_id 
    FROM msdb.dbo.log_shipping_primary_databases
)
ORDER BY run_date DESC, run_time DESC;