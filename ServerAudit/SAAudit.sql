SELECT * FROM sys.fn_get_audit_file(N'/audit/Lab3_ServerAudit_*.sqlaudit', DEFAULT, DEFAULT);

SELECT name, is_state_enabled
FROM sys.server_audits
WHERE name = N'Lab3_ServerAudit';

USE LibDB;
SELECT name, is_state_enabled
FROM sys.database_audit_specifications
WHERE name = N'Lab3_DbAuditSpec';


select * from dbo.Authors;

SELECT *
FROM sys.fn_get_audit_file(
  N'/audit/Lab3_ServerAudit_*.sqlaudit',
  DEFAULT,
  DEFAULT
);
