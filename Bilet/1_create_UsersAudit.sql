-- Создание таблицы аудита для Users
USE LibDB;
GO

CREATE TABLE UsersAudit (
    audit_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    user_id UNIQUEIDENTIFIER NULL,
    username VARCHAR(50) NULL,
    action_type VARCHAR(10) NOT NULL CHECK (action_type IN ('Insert', 'Update', 'Delete')),
    operation_date DATETIMEOFFSET DEFAULT SYSDATETIMEOFFSET(),
    old_email VARCHAR(100) NULL,
    new_email VARCHAR(100) NULL,
    old_is_active BIT NULL,
    new_is_active BIT NULL,
    changed_by VARCHAR(100) DEFAULT SUSER_SNAME(),
    host_name VARCHAR(100) DEFAULT HOST_NAME()
);
GO

CREATE INDEX idx_usersaudit_user_id ON UsersAudit(user_id);
CREATE INDEX idx_usersaudit_operation_date ON UsersAudit(operation_date);
CREATE INDEX idx_usersaudit_action_type ON UsersAudit(action_type);
GO

PRINT 'Таблица UsersAudit создана';