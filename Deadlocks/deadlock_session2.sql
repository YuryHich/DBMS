-- Deadlock session 2 - UPDATE user B first, then wait, then UPDATE user A
-- Uses first two users from LibDB.Users table (opposite order from session 1)

USE LibDB;
GO

DECLARE @userA UNIQUEIDENTIFIER, @userB UNIQUEIDENTIFIER;

SELECT @userA = role_id FROM LibDB.dbo.Roles ORDER BY role_name OFFSET 0 ROWS FETCH NEXT 1 ROW ONLY;
SELECT @userB = role_id FROM LibDB.dbo.Roles ORDER BY role_name OFFSET 1 ROWS FETCH NEXT 1 ROW ONLY;

PRINT 'Session 2: Updating user B = ' + CAST(@userB AS VARCHAR(36));
PRINT 'Session 2: Will wait, then update user A = ' + CAST(@userA AS VARCHAR(36));

BEGIN TRANSACTION;

UPDATE Roles
SET role_name = role_name
WHERE role_id = @userB;

WAITFOR DELAY '00:00:10';

UPDATE Roles
SET role_name = role_name
WHERE role_id = @userA;

COMMIT;
GO