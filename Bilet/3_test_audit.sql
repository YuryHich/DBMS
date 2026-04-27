-- Тестовые операции для проверки аудита
USE LibDB;
GO

-- INSERT: Добавление нового пользователя
DECLARE @role_id UNIQUEIDENTIFIER;
SELECT @role_id = role_id FROM Roles WHERE role_name = 'reader';

INSERT INTO Users (username, email, password_hash, first_name, last_name, role_id, is_active)
VALUES ('testuser1', 'testuser1@test.local', 'hash123', 'Test', 'User1', @role_id, 1);
PRINT 'Добавлен пользователь testuser1';

GO

-- INSERT: Добавление второго пользователя
DECLARE @role_id UNIQUEIDENTIFIER;
SELECT @role_id = role_id FROM Roles WHERE role_name = 'reader';

INSERT INTO Users (username, email, password_hash, first_name, last_name, role_id, is_active)
VALUES ('testuser2', 'testuser2@test.local', 'hash456', 'Test', 'User2', @role_id, 1);
PRINT 'Добавлен пользователь testuser2';

GO

-- UPDATE: Изменение email первого пользователя
UPDATE Users SET email = 'newemail1@test.local' WHERE username = 'testuser1';
PRINT 'Изменен email у testuser1';

-- UPDATE: Деактивация пользователя
UPDATE Users SET is_active = 0 WHERE username = 'testuser2';
PRINT 'Деактивирован testuser2';

GO

-- DELETE: Удаление второго пользователя
DELETE FROM Users WHERE username = 'testuser2';
PRINT 'Удален пользователь testuser2';

GO

-- Просмотр всех аудиторских записей
PRINT '';
PRINT '=== Аудиторские записи ===';
SELECT 
    audit_id,
    user_id,
    username,
    action_type,
    operation_date,
    old_email,
    new_email,
    old_is_active,
    new_is_active,
    changed_by
FROM UsersAudit 
ORDER BY operation_date DESC;