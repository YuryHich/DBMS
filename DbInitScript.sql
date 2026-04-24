CREATE DATABASE LibDB
GO

USE LibDB;
GO
-- Таблица Roles
CREATE TABLE Roles (
    role_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    role_name VARCHAR(20) UNIQUE NOT NULL
);

-- Таблица Users
CREATE TABLE Users (
    user_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    username VARCHAR(50) UNIQUE NOT NULL CHECK (LEN(username) >= 3),
    email VARCHAR(100) UNIQUE NOT NULL CHECK (email LIKE '%_%@_%.__%'),
    password_hash VARCHAR(255) NOT NULL,
    first_name VARCHAR(50),
    last_name VARCHAR(50),
    date_of_birth DATE CHECK (date_of_birth < CAST(GETDATE() AS DATE)),
    registration_date DATETIMEOFFSET DEFAULT SYSDATETIMEOFFSET(),
    role_id UNIQUEIDENTIFIER NOT NULL REFERENCES Roles(role_id),
    is_active BIT DEFAULT 1
);

-- Таблица Authors
CREATE TABLE Authors (
    author_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    date_of_birth DATE CHECK (date_of_birth < CAST(GETDATE() AS DATE)),
    country VARCHAR(50),
    biography NVARCHAR(MAX)
);

-- Таблица Publishers
CREATE TABLE Publishers (
    publisher_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    publisher_name VARCHAR(100) UNIQUE NOT NULL,
    country VARCHAR(50) DEFAULT 'Unknown'
);

-- Таблица Languages
CREATE TABLE Languages (
    language_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    language_name VARCHAR(50) UNIQUE NOT NULL
);

-- Таблица Series
CREATE TABLE Series (
    series_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    series_name VARCHAR(100) UNIQUE NOT NULL,
    description NVARCHAR(MAX)
);

-- Таблица Books
CREATE TABLE Books (
    book_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    isbn VARCHAR(13) UNIQUE NOT NULL,
    title VARCHAR(200) NOT NULL,
    description NVARCHAR(MAX),
    publication_year INT CHECK (publication_year BETWEEN 1000 AND YEAR(GETDATE())),
    publisher_id UNIQUEIDENTIFIER REFERENCES Publishers(publisher_id),
    language_id UNIQUEIDENTIFIER REFERENCES Languages(language_id),
    series_id UNIQUEIDENTIFIER REFERENCES Series(series_id),
    cover_image_path VARCHAR(255),
    default_copy_count INT NOT NULL DEFAULT 1 CHECK (default_copy_count >= 0 AND default_copy_count <= 100),
    CONSTRAINT chk_books_isbn_length CHECK (LEN(isbn) BETWEEN 10 AND 13)
);

-- Таблица Genres
CREATE TABLE Genres (
    genre_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    genre_name VARCHAR(50) UNIQUE NOT NULL
);

-- Таблица Branches
CREATE TABLE Branches (
    branch_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    branch_name VARCHAR(100) NOT NULL,
    address VARCHAR(200),
    city VARCHAR(50) DEFAULT 'Unknown'
);

-- Таблица BookCopies
CREATE TABLE BookCopies (
    copy_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    book_id UNIQUEIDENTIFIER NOT NULL REFERENCES Books(book_id) ON DELETE CASCADE,
    branch_id UNIQUEIDENTIFIER NOT NULL REFERENCES Branches(branch_id) ON DELETE CASCADE,
    status VARCHAR(20) NOT NULL DEFAULT 'available' CHECK (status IN ('available', 'loaned', 'reserved', 'damaged')),
    acquisition_date DATETIMEOFFSET DEFAULT SYSDATETIMEOFFSET()
);

-- Таблица Loans
CREATE TABLE Loans (
    loan_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    copy_id UNIQUEIDENTIFIER NOT NULL REFERENCES BookCopies(copy_id) ON DELETE CASCADE,
    user_id UNIQUEIDENTIFIER NOT NULL REFERENCES Users(user_id) ON DELETE CASCADE,
    loan_date DATETIMEOFFSET NOT NULL,
    due_date DATETIMEOFFSET NOT NULL,
    return_date DATETIMEOFFSET NULL,
    CONSTRAINT chk_loans_due_date CHECK (due_date > loan_date),
    CONSTRAINT chk_loans_return_date CHECK (return_date IS NULL OR return_date >= loan_date)
);

-- Таблица Reservations
CREATE TABLE Reservations (
    reservation_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    book_id UNIQUEIDENTIFIER NOT NULL REFERENCES Books(book_id) ON DELETE CASCADE,
    user_id UNIQUEIDENTIFIER NOT NULL REFERENCES Users(user_id) ON DELETE CASCADE,
    reservation_date DATETIMEOFFSET DEFAULT SYSDATETIMEOFFSET(),
    expiration_date DATETIMEOFFSET NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'fulfilled', 'cancelled')),
    CONSTRAINT chk_reservations_dates CHECK (expiration_date IS NULL OR expiration_date > reservation_date)
);

-- Таблица Fines
CREATE TABLE Fines (
    fine_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    loan_id UNIQUEIDENTIFIER NOT NULL REFERENCES Loans(loan_id) ON DELETE CASCADE,
    amount DECIMAL(10,2) NOT NULL DEFAULT 0.00 CHECK (amount >= 0),
    paid BIT DEFAULT 0,
    fine_date DATETIMEOFFSET DEFAULT SYSDATETIMEOFFSET()
);

-- Таблица Reviews
CREATE TABLE Reviews (
    review_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    book_id UNIQUEIDENTIFIER NOT NULL REFERENCES Books(book_id) ON DELETE CASCADE,
    user_id UNIQUEIDENTIFIER NOT NULL REFERENCES Users(user_id) ON DELETE CASCADE,
    rating INT NOT NULL DEFAULT 3 CHECK (rating >= 1 AND rating <= 5),
    comment NVARCHAR(MAX),
    review_date DATETIMEOFFSET DEFAULT SYSDATETIMEOFFSET()
);

-- Таблица BookAuthors (Many-to-Many)
CREATE TABLE BookAuthors (
    book_author_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    book_id UNIQUEIDENTIFIER NOT NULL REFERENCES Books(book_id) ON DELETE CASCADE,
    author_id UNIQUEIDENTIFIER NOT NULL REFERENCES Authors(author_id) ON DELETE CASCADE,
    CONSTRAINT uq_bookauthors_book_author UNIQUE (book_id, author_id)
);

-- Таблица BookGenres (Many-to-Many)
CREATE TABLE BookGenres (
    book_genre_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    book_id UNIQUEIDENTIFIER NOT NULL REFERENCES Books(book_id) ON DELETE CASCADE,
    genre_id UNIQUEIDENTIFIER NOT NULL REFERENCES Genres(genre_id) ON DELETE CASCADE,
    CONSTRAINT uq_bookgenres_book_genre UNIQUE (book_id, genre_id)
);

-- Таблица AuditLogs
CREATE TABLE AuditLogs (
    log_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    user_id UNIQUEIDENTIFIER REFERENCES Users(user_id) ON DELETE SET NULL,
    action VARCHAR(50) NOT NULL,
    entity_id UNIQUEIDENTIFIER NULL,
    log_date DATETIMEOFFSET DEFAULT SYSDATETIMEOFFSET(),
    details NVARCHAR(MAX)
);

-- History: BooksHistory
CREATE TABLE BooksHistory (
    history_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    operation_date DATETIMEOFFSET DEFAULT SYSDATETIMEOFFSET(),
    operation_type VARCHAR(10) NOT NULL CHECK (operation_type IN ('Insert', 'Update', 'Delete')),
    old_value NVARCHAR(MAX),
    new_value NVARCHAR(MAX),
    username VARCHAR(50) NOT NULL
);

-- History: LoansHistory
CREATE TABLE LoansHistory (
    history_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    operation_date DATETIMEOFFSET DEFAULT SYSDATETIMEOFFSET(),
    operation_type VARCHAR(10) NOT NULL CHECK (operation_type IN ('Insert', 'Update', 'Delete')),
    old_value NVARCHAR(MAX),
    new_value NVARCHAR(MAX),
    username VARCHAR(50) NOT NULL
);

-- =============================================================================
-- Триггеры (T-SQL: встроенная логика, без отдельных функций)
-- =============================================================================

-- Триггер истории для Books (INSERT/UPDATE/DELETE)
GO
CREATE TRIGGER tr_Books_History ON Books
AFTER INSERT, UPDATE, DELETE
AS
SET NOCOUNT ON;
DECLARE @op VARCHAR(10), @oldVal NVARCHAR(MAX), @newVal NVARCHAR(MAX);

IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    SET @op = 'Update';
ELSE IF EXISTS (SELECT 1 FROM inserted)
    SET @op = 'Insert';
ELSE
    SET @op = 'Delete';

IF @op = 'Insert'
    INSERT INTO BooksHistory (operation_type, old_value, new_value, username)
    SELECT 'Insert', NULL,
        CAST(book_id AS VARCHAR(36)) + '|' + ISNULL(title,'') + '|' + ISNULL(isbn,''),
        SUSER_SNAME()
    FROM inserted;
ELSE IF @op = 'Update'
    INSERT INTO BooksHistory (operation_type, old_value, new_value, username)
    SELECT 'Update',
        CAST(d.book_id AS VARCHAR(36)) + '|' + ISNULL(d.title,'') + '|' + ISNULL(d.isbn,''),
        CAST(i.book_id AS VARCHAR(36)) + '|' + ISNULL(i.title,'') + '|' + ISNULL(i.isbn,''),
        SUSER_SNAME()
    FROM inserted i INNER JOIN deleted d ON i.book_id = d.book_id;
ELSE IF @op = 'Delete'
    INSERT INTO BooksHistory (operation_type, old_value, new_value, username)
    SELECT 'Delete', CAST(book_id AS VARCHAR(36)) + '|' + ISNULL(title,'') + '|' + ISNULL(isbn,''), NULL, SUSER_SNAME()
    FROM deleted;
GO

-- Триггер истории для Loans
GO
CREATE TRIGGER tr_Loans_History ON Loans
AFTER INSERT, UPDATE, DELETE
AS
SET NOCOUNT ON;
DECLARE @op VARCHAR(10);

IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    SET @op = 'Update';
ELSE IF EXISTS (SELECT 1 FROM inserted)
    SET @op = 'Insert';
ELSE
    SET @op = 'Delete';

IF @op = 'Insert'
    INSERT INTO LoansHistory (operation_type, old_value, new_value, username)
    SELECT 'Insert', NULL, CAST(loan_id AS VARCHAR(36)) + '|' + CAST(copy_id AS VARCHAR(36)) + '|' + CAST(user_id AS VARCHAR(36)), SUSER_SNAME()
    FROM inserted;
ELSE IF @op = 'Update'
    INSERT INTO LoansHistory (operation_type, old_value, new_value, username)
    SELECT 'Update',
        CAST(d.loan_id AS VARCHAR(36)) + '|' + CAST(d.copy_id AS VARCHAR(36)) + '|' + CAST(d.user_id AS VARCHAR(36)),
        CAST(i.loan_id AS VARCHAR(36)) + '|' + CAST(i.copy_id AS VARCHAR(36)) + '|' + CAST(i.user_id AS VARCHAR(36)),
        SUSER_SNAME()
    FROM inserted i INNER JOIN deleted d ON i.loan_id = d.loan_id;
ELSE IF @op = 'Delete'
    INSERT INTO LoansHistory (operation_type, old_value, new_value, username)
    SELECT 'Delete', CAST(loan_id AS VARCHAR(36)) + '|' + CAST(copy_id AS VARCHAR(36)) + '|' + CAST(user_id AS VARCHAR(36)), NULL, SUSER_SNAME()
    FROM deleted;
GO

-- Триггер создания копий при добавлении книги
GO
CREATE TRIGGER tr_Books_CreateCopies ON Books
AFTER INSERT
AS
SET NOCOUNT ON;
DECLARE @book_id UNIQUEIDENTIFIER, @default_copy_count INT, @target_branch UNIQUEIDENTIFIER, @i INT;

DECLARE cur CURSOR LOCAL FORWARD_ONLY READ_ONLY FOR
    SELECT i.book_id, ISNULL(i.default_copy_count, 0)
    FROM inserted i
    WHERE ISNULL(i.default_copy_count, 0) > 0;

OPEN cur;
FETCH NEXT FROM cur INTO @book_id, @default_copy_count;

WHILE @@FETCH_STATUS = 0
BEGIN
    SELECT TOP 1 @target_branch = branch_id FROM Branches ORDER BY branch_name;

    IF @target_branch IS NOT NULL
    BEGIN
        SET @i = 0;
        WHILE @i < @default_copy_count
        BEGIN
            INSERT INTO BookCopies (book_id, branch_id, status)
            VALUES (@book_id, @target_branch, 'available');
            SET @i = @i + 1;
        END;
    END;

    FETCH NEXT FROM cur INTO @book_id, @default_copy_count;
END;

CLOSE cur;
DEALLOCATE cur;
GO

-- Триггер штрафа при просрочке возврата
GO
CREATE TRIGGER tr_Loans_CreateFineOnOverdue ON Loans
AFTER UPDATE
AS
SET NOCOUNT ON;
DECLARE @loan_id UNIQUEIDENTIFIER, @return_date DATETIMEOFFSET, @due_date DATETIMEOFFSET, @days_overdue INT, @fine_amount DECIMAL(10,2);

IF UPDATE(return_date)
BEGIN
    INSERT INTO Fines (loan_id, amount, paid, fine_date)
    SELECT i.loan_id,
           DATEDIFF(day, i.due_date, i.return_date) * 0.5,
           0,
           SYSDATETIMEOFFSET()
    FROM inserted i
    INNER JOIN deleted d ON i.loan_id = d.loan_id
    WHERE i.return_date IS NOT NULL
      AND d.return_date IS NULL
      AND i.return_date > i.due_date
      AND NOT EXISTS (SELECT 1 FROM Fines f WHERE f.loan_id = i.loan_id);
END;
GO


-- =============================================================================
-- Индексы
-- =============================================================================

CREATE INDEX idx_books_isbn ON Books(isbn);
CREATE INDEX idx_authors_last_name ON Authors(last_name);
CREATE INDEX idx_loans_due_date ON Loans(due_date);
CREATE INDEX idx_loans_user_id ON Loans(user_id);
CREATE INDEX idx_bookcopies_book_id ON BookCopies(book_id);
CREATE INDEX idx_bookcopies_status ON BookCopies(status);
CREATE INDEX idx_users_username ON Users(username);
CREATE INDEX idx_users_email ON Users(email);

-- =============================================================================
-- Начальные данные загружаются из CSV (папка backup_csv). Порядок загрузки:
-- 01_Roles → 02_Languages → 03_Publishers → 04_Genres → 05_Authors → 06_Branches
-- → 07_Series → 08_Books → 09_BookAuthors → 10_BookGenres.
-- Инструкция: DEPLOY.md, скрипт-подсказка: load_from_csv.sql
-- =============================================================================

-- =============================================================================
-- Минимальные тестовые данные для экзаменационных подзадач (backup/restore/replication)
-- =============================================================================
INSERT INTO Roles (role_name)
SELECT 'admin'
WHERE NOT EXISTS (SELECT 1 FROM Roles WHERE role_name = 'admin');

INSERT INTO Roles (role_name)
SELECT 'reader'
WHERE NOT EXISTS (SELECT 1 FROM Roles WHERE role_name = 'reader');

INSERT INTO Branches (branch_name, address, city)
SELECT 'Central Library', 'Lenina 1', 'Minsk'
WHERE NOT EXISTS (SELECT 1 FROM Branches WHERE branch_name = 'Central Library');

INSERT INTO Branches (branch_name, address, city)
SELECT 'West Branch', 'Pobediteley 25', 'Minsk'
WHERE NOT EXISTS (SELECT 1 FROM Branches WHERE branch_name = 'West Branch');

INSERT INTO Publishers (publisher_name, country)
SELECT 'Scribner', 'USA'
WHERE NOT EXISTS (SELECT 1 FROM Publishers WHERE publisher_name = 'Scribner');

INSERT INTO Languages (language_name)
SELECT 'English'
WHERE NOT EXISTS (SELECT 1 FROM Languages WHERE language_name = 'English');

INSERT INTO Genres (genre_name)
SELECT 'Classic'
WHERE NOT EXISTS (SELECT 1 FROM Genres WHERE genre_name = 'Classic');

INSERT INTO Authors (first_name, last_name, date_of_birth, country, biography)
SELECT 'F. Scott', 'Fitzgerald', '1896-09-24', 'USA', N'American novelist'
WHERE NOT EXISTS (
    SELECT 1
    FROM Authors
    WHERE first_name = 'F. Scott' AND last_name = 'Fitzgerald'
);

INSERT INTO Users (username, email, password_hash, first_name, last_name, date_of_birth, role_id, is_active)
SELECT
    'admin',
    'admin@libdb.local',
    'hash_admin',
    N'Admin',
    N'User',
    '1990-01-01',
    r.role_id,
    1
FROM Roles r
WHERE r.role_name = 'admin'
  AND NOT EXISTS (SELECT 1 FROM Users WHERE username = 'admin');

INSERT INTO Books (isbn, title, description, publication_year, publisher_id, language_id, series_id, cover_image_path, default_copy_count)
SELECT
    '9780743273565',
    'The Great Gatsby',
    N'Classic novel used in exam tasks',
    1925,
    p.publisher_id,
    l.language_id,
    NULL,
    NULL,
    2
FROM Publishers p
JOIN Languages l ON l.language_name = 'English'
WHERE p.publisher_name = 'Scribner'
  AND NOT EXISTS (SELECT 1 FROM Books WHERE isbn = '9780743273565');

INSERT INTO BookAuthors (book_id, author_id)
SELECT b.book_id, a.author_id
FROM Books b
JOIN Authors a ON a.first_name = 'F. Scott' AND a.last_name = 'Fitzgerald'
WHERE b.isbn = '9780743273565'
  AND NOT EXISTS (
      SELECT 1
      FROM BookAuthors ba
      WHERE ba.book_id = b.book_id AND ba.author_id = a.author_id
  );

INSERT INTO BookGenres (book_id, genre_id)
SELECT b.book_id, g.genre_id
FROM Books b
JOIN Genres g ON g.genre_name = 'Classic'
WHERE b.isbn = '9780743273565'
  AND NOT EXISTS (
      SELECT 1
      FROM BookGenres bg
      WHERE bg.book_id = b.book_id AND bg.genre_id = g.genre_id
  );

INSERT INTO BookCopies (book_id, branch_id, status)
SELECT b.book_id, br.branch_id, 'available'
FROM Books b
JOIN Branches br ON br.branch_name = 'Central Library'
WHERE b.isbn = '9780743273565'
  AND NOT EXISTS (
      SELECT 1
      FROM BookCopies bc
      WHERE bc.book_id = b.book_id AND bc.branch_id = br.branch_id
  );
