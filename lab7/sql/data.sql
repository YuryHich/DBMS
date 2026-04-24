USE LabDB;
GO

-- =============================================================================
-- 1. НЕЗАВИСИМЫЕ ТАБЛИЦЫ
-- =============================================================================

INSERT INTO dbo.django_content_type (app_label, model) VALUES
('auth', 'permission'),
('auth', 'group'),
('myapp', 'user'),
('myapp', 'institution'),
('myapp', 'doctorprofile'),
('myapp', 'patientprofile');
GO

INSERT INTO dbo.auth_group (name) VALUES
(N'Администраторы'),
(N'Врачи'),
(N'Медсестры');
GO

INSERT INTO dbo.django_migrations (app, name, applied) VALUES
('contenttypes', '0001_initial', SYSDATETIMEOFFSET()),
('auth', '0001_initial', SYSDATETIMEOFFSET()),
('myapp', '0001_initial', SYSDATETIMEOFFSET());
GO

-- institutions (создаем переменные сразу после вставки)
INSERT INTO dbo.institutions (id, name, type, address, phone, accreditation_number, created_at, updated_at) VALUES
(NEWID(), N'Минская клиническая больница №1', 'hospital', N'ул. Фабричная, 5, Минск', '+375 (29) 123-45-67', 'MKB1-ACC-001', SYSDATETIMEOFFSET(), SYSDATETIMEOFFSET()),
(NEWID(), N'Городская поликлиника №25', 'clinic', N'пр. Независимости, 100, Минск', '+375 (29) 345-67-89', 'PC25-ACC-025', SYSDATETIMEOFFSET(), SYSDATETIMEOFFSET()),
(NEWID(), N'МЦ "Здоровье"', 'private_clinic', N'ул. Козлова, 15, Минск', '+375 (29) 765-43-21', 'MCZ-ACC-PR001', SYSDATETIMEOFFSET(), SYSDATETIMEOFFSET());
GO

-- users
INSERT INTO dbo.users (password, last_login, is_superuser, is_staff, is_active, date_joined, email, first_name, last_name, role, created_at, updated_at, profile_photo_url, has_2fa) VALUES
('pbkdf2_sha256$390000$abc$salthashplaceholder', SYSDATETIMEOFFSET(), 1, 1, 1, '2026-01-01T10:00:00+03:00', 'admin@labdb.by', N'Админ', N'Системный', 'admin', SYSDATETIMEOFFSET(), SYSDATETIMEOFFSET(), '/photos/admin.jpg', 1),
('pbkdf2_sha256$390000$def$salthashplaceholder', NULL, 0, 1, 1, '2026-01-15T09:00:00+03:00', 'ivanov@hospital.by', N'Иван', N'Иванов', 'doctor', SYSDATETIMEOFFSET(), SYSDATETIMEOFFSET(), '/photos/ivanov.jpg', 1),
('pbkdf2_sha256$390000$ghi$salthashplaceholder', NULL, 0, 0, 1, '2026-02-01T14:30:00+03:00', 'petrov@patient.by', N'Петр', N'Петров', 'patient', SYSDATETIMEOFFSET(), SYSDATETIMEOFFSET(), '/photos/petrov.jpg', 0);
GO

-- =============================================================================
-- 2. doctor_profiles (БЛОК С ПЕРЕМЕННЫМИ)
-- =============================================================================
BEGIN
    DECLARE @hospital_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM dbo.institutions WHERE name LIKE '%больница%' ORDER BY id);
    DECLARE @doctor_user_id BIGINT = 2; -- доктор Иванов
    DECLARE @doctor1_id UNIQUEIDENTIFIER = NEWID();
    
    INSERT INTO dbo.doctor_profiles (id, specialty, license_number, phone, email, created_at, updated_at, affiliated_institution_id, user_id) VALUES
    (@doctor1_id, N'Кардиолог', 'LIC-001234', '+375291234567', 'ivanov@hospital.by', SYSDATETIMEOFFSET(), SYSDATETIMEOFFSET(), @hospital_id, @doctor_user_id);
END
GO

-- =============================================================================
-- 3. patient_profiles
-- =============================================================================
BEGIN
    DECLARE @doctor1_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM dbo.doctor_profiles ORDER BY id);
    DECLARE @patient_user_id BIGINT = 3; -- пациент Петров
    
    INSERT INTO dbo.patient_profiles (id, date_of_birth, sex, blood_type, height_cm, weight_kg, emergency_contact, address, phone, created_at, updated_at, primary_physician_id, user_id) VALUES
    (NEWID(), '1985-03-15', 'M', 'A+', 180, 85.50, '{"name": "Мария Иванова", "phone": "+375291111111"}', N'ул. Ленина 10, Минск', '+375297778899', SYSDATETIMEOFFSET(), SYSDATETIMEOFFSET(), @doctor1_id, @patient_user_id);
END
GO

-- =============================================================================
-- 4. encounters
-- =============================================================================
BEGIN
    DECLARE @patient1_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM dbo.patient_profiles ORDER BY id);
    DECLARE @doctor1_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM dbo.doctor_profiles ORDER BY id);
    DECLARE @hospital_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM dbo.institutions WHERE name LIKE '%больница%' ORDER BY id);
    DECLARE @encounter1_id UNIQUEIDENTIFIER = NEWID();
    
    INSERT INTO dbo.encounters (id, start_datetime, end_datetime, reason, status, notes, created_at, updated_at, clinician_id, institution_id, patient_id) VALUES
    (@encounter1_id, '2026-02-28T10:00:00+03:00', '2026-02-28T11:30:00+03:00', N'Плановый осмотр', 'completed', N'Жалобы на головные боли и АД 160/100', SYSDATETIMEOFFSET(), SYSDATETIMEOFFSET(), @doctor1_id, @hospital_id, @patient1_id);
END
GO

-- =============================================================================
-- 5. diagnoses, medication_requests, lab_test_orders (БЛОК)
-- =============================================================================
BEGIN
    DECLARE @encounter1_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM dbo.encounters ORDER BY id DESC);
    DECLARE @doctor1_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM dbo.doctor_profiles ORDER BY id);
    
    -- diagnoses
    INSERT INTO dbo.diagnoses (id, code, display, onset_date, status, created_at, updated_at, encounter_id) VALUES
    (NEWID(), 'I10', N'Артериальная гипертензия I стадии', '2026-01-15', 'active', SYSDATETIMEOFFSET(), SYSDATETIMEOFFSET(), @encounter1_id);
    
    -- medication_requests
    INSERT INTO dbo.medication_requests (id, medication_code, medication_name, dose, dose_unit, route, frequency, duration, instruction, status, created_at, updated_at, encounter_id, prescriber_id) VALUES
    (NEWID(), 'C10BA02', N'Атенолол', '50', 'mg', 'oral', '1 раз в сутки', '30 дней', N'Принимать утром после еды', 'active', SYSDATETIMEOFFSET(), SYSDATETIMEOFFSET(), @encounter1_id, @doctor1_id);
    
    -- lab_test_orders
    INSERT INTO dbo.lab_test_orders (id, test_code, test_name, order_datetime, status, specimen_type, sample_id, created_at, updated_at, encounter_id, performer_id) VALUES
    (NEWID(), '718-7', N'Глюкоза в крови', SYSDATETIMEOFFSET(), 'completed', 'blood', 'SAMPLE-GLU001', SYSDATETIMEOFFSET(), SYSDATETIMEOFFSET(), @encounter1_id, @doctor1_id);
END
GO

-- =============================================================================
-- 6. lab_test_results
-- =============================================================================
BEGIN
    DECLARE @lab_order_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM dbo.lab_test_orders ORDER BY id DESC);
    DECLARE @admin_user_id BIGINT = 1;
    
    INSERT INTO dbo.lab_test_results (id, result_datetime, value_numeric, unit, reference_range, interpretation, created_at, updated_at, acquired_by_id, lab_test_order_id) VALUES
    (NEWID(), SYSDATETIMEOFFSET(), 5.8, 'mmol/L', '3.9-5.6', 'норма', SYSDATETIMEOFFSET(), SYSDATETIMEOFFSET(), @admin_user_id, @lab_order_id);
END
GO

-- =============================================================================
-- 7. audit_logs и системные
-- =============================================================================
INSERT INTO dbo.audit_logs (id, action, entity_name, entity_id, [timestamp], description, user_id) VALUES
(NEWID(), N'CREATE', 'encounter', (SELECT TOP 1 id FROM dbo.encounters ORDER BY id DESC), SYSDATETIMEOFFSET(), N'Создан плановый осмотр', 2);
GO
