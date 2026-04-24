USE LabDB;
GO

INSERT INTO dbo.users (
    password, last_login, is_superuser, is_staff, is_active, 
    date_joined, email, first_name, last_name, role, 
    created_at, updated_at, profile_photo_url, has_2fa
) VALUES
-- Администратор системы
(N'pbkdf2_sha256$390000$abc123$hashedpassword123==', '2026-03-15 09:00:00 +03:00', 1, 1, 1, 
 '2025-01-15 10:30:00 +03:00', N'admin@labdb.med', N'Иван', N'Петров', N'admin',
 '2025-01-15 10:30:00 +03:00', '2026-03-15 09:00:00 +03:00', N'/static/profiles/admin.jpg', 1),

-- Главный врач
(N'pbkdf2_sha256$390000$def456$hashedpassword456==', '2026-03-14 16:45:00 +03:00', 0, 1, 1, 
 '2025-02-01 14:20:00 +03:00', N'chief@hospital.by', N'Мария', N'Иванова', N'chief_doctor',
 '2025-02-01 14:20:00 +03:00', '2026-03-14 16:45:00 +03:00', N'/static/profiles/chief.jpg', 1),

-- Кардиолог
(N'pbkdf2_sha256$390000$ghi789$hashedpassword789==', NULL, 0, 1, 1, 
 '2025-03-10 09:15:00 +03:00', N'cardiologist@test.med', N'Алексей', N'Сидоров', N'doctor',
 '2025-03-10 09:15:00 +03:00', '2026-03-10 09:15:00 +03:00', N'/static/profiles/doctor1.jpg', 0),

-- Терапевт
(N'pbkdf2_sha256$390000$jkl012$hashedtherapistpass==', '2026-03-12 11:30:00 +03:00', 0, 1, 1, 
 '2025-04-05 13:00:00 +03:00', N'therapist@clinic.by', N'Елена', N'Козлова', N'doctor',
 '2025-04-05 13:00:00 +03:00', '2026-03-12 11:30:00 +03:00', N'/static/profiles/doctor2.jpg', 1),

-- Медсестра
(N'pbkdf2_sha256$390000$mno345$nursepasshashed==', '2026-03-15 08:20:00 +03:00', 0, 1, 1, 
 '2025-05-20 16:45:00 +03:00', N'nurse1@hospital.by', N'Анна', N'Смирнова', N'nurse',
 '2025-05-20 16:45:00 +03:00', '2026-03-15 08:20:00 +03:00', N'/static/profiles/nurse1.jpg', 0),

-- Пациент 1
(N'pbkdf2_sha256$390000$pqr678$patient1pass==', NULL, 0, 0, 1, 
 '2025-06-12 10:00:00 +03:00', N'patient1@email.com', N'Петр', N'Волков', N'patient',
 '2025-06-12 10:00:00 +03:00', '2026-03-12 10:00:00 +03:00', N'/static/profiles/patient1.jpg', 0),

-- Пациент 2 (с 2FA)
(N'pbkdf2_sha256$390000$stu901$patient2pass==', '2026-03-13 14:15:00 +03:00', 0, 0, 1, 
 '2025-07-01 11:30:00 +03:00', N'anna.patient@test.com', N'Анна', N'Морозова', N'patient',
 '2025-07-01 11:30:00 +03:00', '2026-03-13 14:15:00 +03:00', N'/static/profiles/patient2.jpg', 1),

-- Лаборант
(N'pbkdf2_sha256$390000$vwx234$labtechpass==', '2026-03-14 15:20:00 +03:00', 0, 1, 1, 
 '2025-08-18 09:00:00 +03:00', N'lab@labdb.med', N'Дмитрий', N'Кузнецов', N'lab_technician',
 '2025-08-18 09:00:00 +03:00', '2026-03-14 15:20:00 +03:00', N'/static/profiles/labtech.jpg', 0),

-- Фармацевт
(N'pbkdf2_sha256$390000$yza567$pharmpass==', NULL, 0, 1, 1, 
 '2025-09-25 12:45:00 +03:00', N'pharmacy@clinic.by', N'Ольга', N'Николаева', N'pharmacist',
 '2025-09-25 12:45:00 +03:00', '2026-03-15 12:45:00 +03:00', N'/static/profiles/pharmacist.jpg', 1),

-- Неактивный пользователь (для тестирования)
(N'pbkdf2_sha256$390000$bcd890$inactivepass==', NULL, 0, 0, 0, 
 '2025-10-30 17:00:00 +03:00', N'inactive@test.med', N'Тест', N'Отключен', N'patient',
 '2025-10-30 17:00:00 +03:00', '2025-12-01 10:00:00 +03:00', N'/static/profiles/default.jpg', 0);

GO

-- Проверка вставленных записей
SELECT id, email, first_name, last_name, role, is_active, has_2fa 
FROM dbo.users 
ORDER BY date_joined;
