-- Состояние базы на secondary
SELECT 
    name,
    state_desc,
    recovery_model_desc,
    is_in_standby
FROM sys.databases 
WHERE name = 'LibDB';

-- Статус LS на secondary
SELECT 
    secondary_database,
    last_copied_file,
    last_copied_date,
    last_restored_file,
    last_restored_date,
    last_restored_latency
FROM msdb.dbo.log_shipping_secondary_databases;

-- Проверка копирования и восстановления логов
SELECT TOP 5 
    j.name AS job_name,
    h.run_date,
    h.run_time,
    h.message
FROM msdb.dbo.sysjobs j
JOIN msdb.dbo.sysjobhistory h ON j.job_id = h.job_id
WHERE j.name LIKE '%LabDB%' OR j.name LIKE '%copy%' OR j.name LIKE '%restore%'
ORDER BY h.run_date DESC, h.run_time DESC;



-- 1. Проверяем что secondary получил все логи
SELECT 
    secondary_database,
    last_restored_date
FROM msdb.dbo.log_shipping_secondary_databases;

-- 2. Завершаем цепочку восстановления
USE master;
RESTORE DATABASE LibDB WITH RECOVERY;

-- 3. Проверяем состояние базы
SELECT 
    name,
    state_desc,
    is_in_standby
FROM sys.databases 
WHERE name = 'LibDB';

-- 4. Проверяем данные (должны быть актуальные на момент последнего TRN)
USE LibDB;
SELECT COUNT(*) FROM Authors; -- любые проверочные запросы

-- 5. Проверяем, что база доступна для записи
CREATE TABLE test_failover (id INT, test_date DATETIME DEFAULT GETDATE());
INSERT INTO test_failover (id) VALUES (1);
SELECT * FROM test_failover;