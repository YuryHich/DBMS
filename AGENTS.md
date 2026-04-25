# AGENTS.md

## Quick Facts

- **SQL Server 2022** running in Docker (3 instances: sql1, sql2, sql3)
- **SA password**: `YourStrongPassw0rd!`
- **Ports**: `14331` (sql1), `14332` (sql2), `14333` (sql3)
- **MailHog**: `8025` (web UI), `1025` (SMTP)
- **Connect**: `sqlcmd -S localhost,14331 -U sa -P 'YourStrongPassw0rd!' -C`

## Docker Commands

```bash
docker compose up -d          # Start all SQL Servers
docker compose ps            # Check status
docker exec -it sql1 bash     # Shell into sql1 container
docker restart sql1          # Restart sql1
```

## Database Setup

Run `DbInitScript.sql` to create `LibDB` database with tables:
- Users, Roles, Authors, Publishers, Languages, Series, Books, Genres, Branches, etc.

Alternative lab schema: see `lab7_Yarik/sql/schema.sql` → `ProjectDB_Lab7`

## Key Constraints

- SQL Server Agent on Linux (Docker): AlertEngine is disabled — use SQL Agent Job instead of Alerts
- Enable agent: `MSSQL_AGENT_ENABLED=true` env var
- Database Mail profile on Linux: set via `mssql-conf set sqlagent.databasemailprofile <name>`, then restart container
- For deadlock alerting: create XEvents session + polling job (not alert-based)

## Deadlock Simulation

Deadlock scripts are in `Deadlocks/` folder (for LibDB).

Run from two terminals:

```bash
# Terminal 1
sqlcmd -S localhost,14331 -U sa -P 'YourStrongPassw0rd!' -C -i Deadlocks/deadlock_session1.sql

# Terminal 2 (immediately after starting Terminal 1)
sqlcmd -S localhost,14331 -U sa -P 'YourStrongPassw0rd!' -C -i Deadlocks/deadlock_session2.sql
```

## Extended Events Queries

```sql
-- Create session for deadlocks
CREATE EVENT SESSION DeadlockCapture ON SERVER
ADD EVENT sqlserver.xml_deadlock_report
ADD TARGET package0.event_file(SET filename = N'/var/opt/mssql/xel/deadlocks.xel', max_file_size = 10, max_rollover_files = 5)
WITH (STARTUP_STATE = ON);

ALTER EVENT SESSION DeadlockCapture ON SERVER STATE = START;

-- Read XEL file
SELECT event_data, file_name FROM sys.fn_xe_file_target_read_file('/var/opt/mssql/xel/deadlocks*.xel', DEFAULT, DEFAULT, DEFAULT);
```

## Validation Scripts

Each lab has a validation script:
- `*/Validation.sql` — verify lab completion
- Run via sqlcmd: `sqlcmd -S localhost,14331 -U sa -P 'YourStrongPassw0rd!' -i validation.sql`