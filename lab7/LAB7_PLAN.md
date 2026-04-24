> **Важно:** На Windows SQL Agent использует AlertEngine, который мониторит Windows Event Log и при появлении ошибки 1205 автоматически срабатывает. **На Linux (и в Docker) AlertEngine отключён** — это [официально задокументированное ограничение](https://learn.microsoft.com/en-us/sql/linux/sql-server-linux-editions-and-components-2022) (раздел «Unsupported features → SQL Server Agent → Alerts»). В логе агента это видно как `[375] Warning: The AlertEngine engine has been disabled`. Поэтому вместо алерта мы используем Parsing Service, который каждые 30 секунд проверяет XEL-файл на новые дедлоки и шлёт письмо через smtp.


## Симуляция дедлока

Дедлок возникает когда:

Сессия A блокирует ресурс X и ждёт ресурс Y

Сессия B блокирует ресурс Y и ждёт ресурс X

Здесь ресурсы — две разные строки в таблице.

Нужны две параллельные клиентские сессии через sqlcmd в двух терминалах.

В репозитории лежат готовые скрипты:

sql/deadlock_session1.sql — сначала счёт A, потом B

sql/deadlock_session2.sql — сначала B, потом A

Терминал 1 — запуск первой сессии (она сделает первый UPDATE, затем 10 секунд WAITFOR):

```bash
SQLCMDPASSWORD='YourStrongPassw0rd!' sqlcmd -S localhost,14331 -U sa -C -i sql/deadlock_session1.sql
```

Терминал 2 — сразу после старта первой команды (в течение 10 секунд):

```bash
SQLCMDPASSWORD='YourStrongPassw0rd!' sqlcmd -S localhost,14331 -U sa -C -i sql/deadlock_session2.sql
```

Одна из сессий выведет сообщение об ошибке 1205 (deadlock victim) и откатит транзакцию; вторая завершит COMMIT.

## Extended Events — сессия и сохранение в файл для дедлоков

Для создания:

```sql
CREATE EVENT SESSION [Deadlock_XE]
ON SERVER
ADD EVENT sqlserver.xml_deadlock_report
ADD TARGET package0.event_file(
    SET filename = N'/var/opt/mssql/xel/deadlock_session.xel',
         max_file_size = 5,
         max_rollover_files = 20
)
WITH (STARTUP_STATE = OFF);

ALTER EVENT SESSION [Deadlock_XE] ON SERVER STATE = START;
```

Для чтения:

```sql
SELECT
    event_data,
    file_name
FROM sys.fn_xe_file_target_read_file(
    N'/var/opt/mssql/xel/deadlock_session*.xel',
    DEFAULT,
    DEFAULT,
    DEFAULT
);
```

Контрольные вопросы (краткие ответы)

1. Почему дедлок — не просто блокировка?
Обычная блокировка разрешается — одна сессия ждёт другую и продолжает. Дедлок — круговое ожидание: A ждёт B, B ждёт A. Без внешнего вмешательства это никогда не разрешится. SQL Server обнаруживает цикл и принудительно откатывает одну транзакцию (жертву) с ошибкой 1205. Жертва выбирается по минимальной стоимости отката.

2. Что даёт xml_deadlock_report?
XML-граф с полной информацией: какие транзакции участвовали, какие ресурсы (таблицы, строки) они держали и ждали, кто стал жертвой, какие запросы выполнялись. На основе этого можно найти и устранить причину дедлока.

3. Как снизить вероятность дедлоков?
Обращаться к строкам (таблицам) всегда в одном порядке — например, везде сначала счёт с меньшим id, потом с большим
Делать транзакции короткими
Использовать индексы (меньше строк блокируется)
Использовать уровень изоляции READ COMMITTED SNAPSHOT (RCSI) — читатели не блокируют писателей
