-- Скрипт проверки наличия аудиторских записей после Log Shipping / восстановления

RESTORE DATABASE LibDB WITH RECOVERY;
USE LibDB;
GO

PRINT '=== Проверка таблицы UsersAudit после восстановления ===';
PRINT '';

-- Общая статистика
SELECT 
    COUNT(*) AS total_audit_records,
    SUM(CASE WHEN action_type = 'Insert' THEN 1 ELSE 0 END) AS insert_count,
    SUM(CASE WHEN action_type = 'Update' THEN 1 ELSE 0 END) AS update_count,
    SUM(CASE WHEN action_type = 'Delete' THEN 1 ELSE 0 END) AS delete_count,
    MIN(operation_date) AS first_operation,
    MAX(operation_date) AS last_operation
FROM UsersAudit;

PRINT '';

-- Детализация по действиям
SELECT 
    action_type,
    COUNT(*) AS cnt,
    MIN(operation_date) AS earliest,
    MAX(operation_date) AS latest
FROM UsersAudit
GROUP BY action_type
ORDER BY action_type;

PRINT '';

-- Последние 10 записей
PRINT '=== Последние 10 аудиторских записей ===';
SELECT TOP 10
    username,
    action_type,
    old_email,
    new_email,
    old_is_active,
    new_is_active,
    operation_date,
    changed_by
FROM UsersAudit
ORDER BY operation_date DESC;

-- Проверка что таблица содержит данные (для валидации)
IF (SELECT COUNT(*) FROM UsersAudit) > 0
    PRINT '>>> Аудит работает корректно! Записи присутствуют.';
ELSE
    PRINT '>>> ВНИМАНИЕ: Аудиторские записи не найдены!';
GO