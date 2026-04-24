USE [LibDB];
SELECT u.name AS user_name, r.name AS role_name
FROM sys.database_role_members drm
JOIN sys.database_principals r ON drm.role_principal_id = r.principal_id
JOIN sys.database_principals u ON drm.member_principal_id = u.principal_id
ORDER BY u.name, r.name;


use LibDB;
GO
INSERT INTO dbo.Authors (first_name, last_name, date_of_birth, biography)
VALUES 
    ('Иван', 'Тургенев', '1818-11-09', 'Русский писатель-реалист'),
    ('Фёдор', 'Достоевский', '1821-11-11', 'Русский писатель и мыслитель'),
    ('Лев', 'Толстой', '1828-09-09', 'Граф, русский писатель и мыслитель');


