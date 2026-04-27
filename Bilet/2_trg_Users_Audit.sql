-- DML-триггер для аудита таблицы Users
USE LibDB;
GO

CREATE TRIGGER tr_Users_Audit ON Users
AFTER INSERT, UPDATE, DELETE
AS
SET NOCOUNT ON;

DECLARE @action VARCHAR(10);

IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    SET @action = 'Update';
ELSE IF EXISTS (SELECT 1 FROM inserted)
    SET @action = 'Insert';
ELSE
    SET @action = 'Delete';

IF @action = 'Insert'
BEGIN
    INSERT INTO UsersAudit (user_id, username, action_type, new_email, new_is_active)
    SELECT user_id, username, 'Insert', email, is_active 
    FROM inserted;
END

ELSE IF @action = 'Update'
BEGIN
    INSERT INTO UsersAudit (user_id, username, action_type, old_email, new_email, old_is_active, new_is_active)
    SELECT i.user_id, i.username, 'Update', d.email, i.email, d.is_active, i.is_active
    FROM inserted i 
    INNER JOIN deleted d ON i.user_id = d.user_id;
END

ELSE  -- Delete
BEGIN
    INSERT INTO UsersAudit (user_id, username, action_type, old_email, old_is_active)
    SELECT user_id, username, 'Delete', email, is_active 
    FROM deleted;
END
GO

PRINT 'Триггер tr_Users_Audit создан';