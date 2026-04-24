SELECT name, is_encrypted FROM sys.databases WHERE name = N'LibDB';
SELECT encryption_state FROM sys.dm_database_encryption_keys
WHERE database_id = DB_ID(N'LibDB');
