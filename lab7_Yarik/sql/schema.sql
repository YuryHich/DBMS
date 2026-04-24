CREATE DATABASE LabDB
GO

USE LabDB;

-- =============================================================================
-- TABLES (creation order respects FK dependencies)
-- =============================================================================

-- django_content_type (no dependencies)
CREATE TABLE dbo.django_content_type (
    id INT NOT NULL IDENTITY(1,1),
    app_label NVARCHAR(100) NOT NULL,
    model NVARCHAR(100) NOT NULL,
    CONSTRAINT django_content_type_pkey PRIMARY KEY (id),
    CONSTRAINT django_content_type_app_label_model_76bd3d3b_uniq UNIQUE (app_label, model)
);

-- auth_group (no dependencies)
CREATE TABLE dbo.auth_group (
    id INT NOT NULL IDENTITY(1,1),
    name NVARCHAR(150) NOT NULL,
    CONSTRAINT auth_group_pkey PRIMARY KEY (id),
    CONSTRAINT auth_group_name_key UNIQUE (name)
);

-- django_migrations (no dependencies)
CREATE TABLE dbo.django_migrations (
    id BIGINT NOT NULL IDENTITY(1,1),
    app NVARCHAR(255) NOT NULL,
    name NVARCHAR(255) NOT NULL,
    applied DATETIMEOFFSET NOT NULL,
    CONSTRAINT django_migrations_pkey PRIMARY KEY (id)
);

-- users (no dependencies)
CREATE TABLE dbo.users (
    id BIGINT NOT NULL IDENTITY(1,1),
    password NVARCHAR(128) NOT NULL,
    last_login DATETIMEOFFSET NULL,
    is_superuser BIT NOT NULL,
    is_staff BIT NOT NULL,
    is_active BIT NOT NULL,
    date_joined DATETIMEOFFSET NOT NULL,
    email NVARCHAR(254) NOT NULL,
    first_name NVARCHAR(150) NOT NULL,
    last_name NVARCHAR(150) NOT NULL,
    role NVARCHAR(50) NOT NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    profile_photo_url NVARCHAR(200) NOT NULL,
    has_2fa BIT NOT NULL,
    CONSTRAINT users_pkey PRIMARY KEY (id),
    CONSTRAINT users_email_key UNIQUE (email)
);

-- django_session (no dependencies)
CREATE TABLE dbo.django_session (
    session_key NVARCHAR(40) NOT NULL,
    session_data NVARCHAR(MAX) NOT NULL,
    expire_date DATETIMEOFFSET NOT NULL,
    CONSTRAINT django_session_pkey PRIMARY KEY (session_key)
);

-- auth_permission (depends: django_content_type)
CREATE TABLE dbo.auth_permission (
    id INT NOT NULL IDENTITY(1,1),
    name NVARCHAR(255) NOT NULL,
    content_type_id INT NOT NULL,
    codename NVARCHAR(100) NOT NULL,
    CONSTRAINT auth_permission_pkey PRIMARY KEY (id),
    CONSTRAINT auth_permission_content_type_id_codename_01ab375a_uniq UNIQUE (content_type_id, codename),
    CONSTRAINT auth_permission_content_type_id_2f476e4b_fk_django_co
        FOREIGN KEY (content_type_id) REFERENCES dbo.django_content_type (id)
);

-- institutions (no dependencies)
CREATE TABLE dbo.institutions (
    id UNIQUEIDENTIFIER NOT NULL,
    name NVARCHAR(255) NOT NULL,
    type NVARCHAR(20) NOT NULL,
    address NVARCHAR(MAX) NULL,
    phone NVARCHAR(50) NULL,
    accreditation_number NVARCHAR(100) NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    CONSTRAINT institutions_pkey PRIMARY KEY (id)
);

-- doctor_profiles (depends: users, institutions)
CREATE TABLE dbo.doctor_profiles (
    id UNIQUEIDENTIFIER NOT NULL,
    specialty NVARCHAR(200) NULL,
    license_number NVARCHAR(100) NULL,
    phone NVARCHAR(50) NULL,
    email NVARCHAR(254) NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    affiliated_institution_id UNIQUEIDENTIFIER NULL,
    user_id BIGINT NOT NULL,
    CONSTRAINT doctor_profiles_pkey PRIMARY KEY (id),
    CONSTRAINT doctor_profiles_user_id_key UNIQUE (user_id),
    CONSTRAINT doctor_profiles_affiliated_instituti_3d6f9d5c_fk_instituti
        FOREIGN KEY (affiliated_institution_id) REFERENCES dbo.institutions (id),
    CONSTRAINT doctor_profiles_user_id_86fd6849_fk_users_id
        FOREIGN KEY (user_id) REFERENCES dbo.users (id)
);

-- patient_profiles (depends: users, doctor_profiles)
CREATE TABLE dbo.patient_profiles (
    id UNIQUEIDENTIFIER NOT NULL,
    date_of_birth DATE NULL,
    sex NVARCHAR(10) NULL,
    blood_type NVARCHAR(3) NULL,
    height_cm INT NULL,
    weight_kg DECIMAL(6,2) NULL,
    emergency_contact NVARCHAR(MAX) NULL,  -- JSON stored as text (was jsonb)
    address NVARCHAR(MAX) NULL,
    phone NVARCHAR(30) NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    primary_physician_id UNIQUEIDENTIFIER NULL,
    user_id BIGINT NOT NULL,
    CONSTRAINT patient_profiles_pkey PRIMARY KEY (id),
    CONSTRAINT patient_profiles_user_id_key UNIQUE (user_id),
    CONSTRAINT patient_profiles_height_cm_check CHECK (height_cm IS NULL OR height_cm >= 0),
    CONSTRAINT patient_profiles_primary_physician_id_bfcc64d1_fk_doctor_pr
        FOREIGN KEY (primary_physician_id) REFERENCES dbo.doctor_profiles (id),
    CONSTRAINT patient_profiles_user_id_e4d82ea0_fk_users_id
        FOREIGN KEY (user_id) REFERENCES dbo.users (id)
);

-- encounters (depends: doctor_profiles, institutions, patient_profiles)
CREATE TABLE dbo.encounters (
    id UNIQUEIDENTIFIER NOT NULL,
    start_datetime DATETIMEOFFSET NOT NULL,
    end_datetime DATETIMEOFFSET NULL,
    reason NVARCHAR(MAX) NULL,
    status NVARCHAR(20) NOT NULL,
    notes NVARCHAR(MAX) NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    clinician_id UNIQUEIDENTIFIER NULL,
    institution_id UNIQUEIDENTIFIER NULL,
    patient_id UNIQUEIDENTIFIER NOT NULL,
    CONSTRAINT encounters_pkey PRIMARY KEY (id),
    CONSTRAINT encounters_clinician_id_3f02e877_fk_doctor_profiles_id
        FOREIGN KEY (clinician_id) REFERENCES dbo.doctor_profiles (id),
    CONSTRAINT encounters_institution_id_7d897322_fk_institutions_id
        FOREIGN KEY (institution_id) REFERENCES dbo.institutions (id),
    CONSTRAINT encounters_patient_id_f9d0c6b6_fk_patient_profiles_id
        FOREIGN KEY (patient_id) REFERENCES dbo.patient_profiles (id)
);

-- diagnoses (depends: encounters)
CREATE TABLE dbo.diagnoses (
    id UNIQUEIDENTIFIER NOT NULL,
    code NVARCHAR(100) NULL,
    display NVARCHAR(255) NOT NULL,
    onset_date DATE NULL,
    resolution_date DATE NULL,
    status NVARCHAR(20) NOT NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    encounter_id UNIQUEIDENTIFIER NOT NULL,
    CONSTRAINT diagnoses_pkey PRIMARY KEY (id),
    CONSTRAINT diagnoses_encounter_id_76456aea_fk_encounters_id
        FOREIGN KEY (encounter_id) REFERENCES dbo.encounters (id)
);

-- django_admin_log (depends: django_content_type, users)
CREATE TABLE dbo.django_admin_log (
    id INT NOT NULL IDENTITY(1,1),
    action_time DATETIMEOFFSET NOT NULL,
    object_id NVARCHAR(MAX) NULL,
    object_repr NVARCHAR(200) NOT NULL,
    action_flag SMALLINT NOT NULL,
    change_message NVARCHAR(MAX) NOT NULL,
    content_type_id INT NULL,
    user_id BIGINT NOT NULL,
    CONSTRAINT django_admin_log_pkey PRIMARY KEY (id),
    CONSTRAINT django_admin_log_action_flag_check CHECK (action_flag >= 0),
    CONSTRAINT django_admin_log_content_type_id_c4bce8eb_fk_django_co
        FOREIGN KEY (content_type_id) REFERENCES dbo.django_content_type (id),
    CONSTRAINT django_admin_log_user_id_c564eba6_fk_users_id
        FOREIGN KEY (user_id) REFERENCES dbo.users (id)
);

-- auth_group_permissions (depends: auth_group, auth_permission)
CREATE TABLE dbo.auth_group_permissions (
    id BIGINT NOT NULL IDENTITY(1,1),
    group_id INT NOT NULL,
    permission_id INT NOT NULL,
    CONSTRAINT auth_group_permissions_pkey PRIMARY KEY (id),
    CONSTRAINT auth_group_permissions_group_id_permission_id_0cd325b0_uniq UNIQUE (group_id, permission_id),
    CONSTRAINT auth_group_permissions_group_id_b120cbf9_fk_auth_group_id
        FOREIGN KEY (group_id) REFERENCES dbo.auth_group (id),
    CONSTRAINT auth_group_permissio_permission_id_84c5c92e_fk_auth_perm
        FOREIGN KEY (permission_id) REFERENCES dbo.auth_permission (id)
);

-- users_groups (depends: users, auth_group)
CREATE TABLE dbo.users_groups (
    id BIGINT NOT NULL IDENTITY(1,1),
    user_id BIGINT NOT NULL,
    group_id INT NOT NULL,
    CONSTRAINT users_groups_pkey PRIMARY KEY (id),
    CONSTRAINT users_groups_user_id_group_id_fc7788e8_uniq UNIQUE (user_id, group_id),
    CONSTRAINT users_groups_user_id_f500bee5_fk_users_id
        FOREIGN KEY (user_id) REFERENCES dbo.users (id),
    CONSTRAINT users_groups_group_id_2f3517aa_fk_auth_group_id
        FOREIGN KEY (group_id) REFERENCES dbo.auth_group (id)
);

-- users_user_permissions (depends: users, auth_permission)
CREATE TABLE dbo.users_user_permissions (
    id BIGINT NOT NULL IDENTITY(1,1),
    user_id BIGINT NOT NULL,
    permission_id INT NOT NULL,
    CONSTRAINT users_user_permissions_pkey PRIMARY KEY (id),
    CONSTRAINT users_user_permissions_user_id_permission_id_3b86cbdf_uniq UNIQUE (user_id, permission_id),
    CONSTRAINT users_user_permissions_user_id_92473840_fk_users_id
        FOREIGN KEY (user_id) REFERENCES dbo.users (id),
    CONSTRAINT users_user_permissio_permission_id_6d08dcd2_fk_auth_perm
        FOREIGN KEY (permission_id) REFERENCES dbo.auth_permission (id)
);

-- medication_requests (depends: encounters, doctor_profiles)
CREATE TABLE dbo.medication_requests (
    id UNIQUEIDENTIFIER NOT NULL,
    medication_code NVARCHAR(100) NULL,
    medication_name NVARCHAR(255) NOT NULL,
    dose NVARCHAR(100) NULL,
    dose_unit NVARCHAR(50) NULL,
    route NVARCHAR(20) NULL,
    frequency NVARCHAR(100) NULL,
    duration NVARCHAR(100) NULL,
    instruction NVARCHAR(MAX) NULL,
    status NVARCHAR(20) NOT NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    encounter_id UNIQUEIDENTIFIER NOT NULL,
    prescriber_id UNIQUEIDENTIFIER NULL,
    CONSTRAINT medication_requests_pkey PRIMARY KEY (id),
    CONSTRAINT medication_requests_encounter_id_c6590459_fk_encounters_id
        FOREIGN KEY (encounter_id) REFERENCES dbo.encounters (id),
    CONSTRAINT medication_requests_prescriber_id_604cf30b_fk_doctor_pr
        FOREIGN KEY (prescriber_id) REFERENCES dbo.doctor_profiles (id)
);

-- token_blacklist_outstandingtoken (depends: users)
CREATE TABLE dbo.token_blacklist_outstandingtoken (
    id BIGINT NOT NULL IDENTITY(1,1),
    token NVARCHAR(MAX) NOT NULL,
    created_at DATETIMEOFFSET NULL,
    expires_at DATETIMEOFFSET NOT NULL,
    user_id BIGINT NULL,
    jti NVARCHAR(255) NOT NULL,
    CONSTRAINT token_blacklist_outstandingtoken_pkey PRIMARY KEY (id),
    CONSTRAINT token_blacklist_outstandingtoken_jti_hex_d9bdf6f7_uniq UNIQUE (jti),
    CONSTRAINT token_blacklist_outstandingtoken_user_id_83bc629a_fk_users_id
        FOREIGN KEY (user_id) REFERENCES dbo.users (id)
);

-- token_blacklist_blacklistedtoken (depends: token_blacklist_outstandingtoken)
CREATE TABLE dbo.token_blacklist_blacklistedtoken (
    id BIGINT NOT NULL IDENTITY(1,1),
    blacklisted_at DATETIMEOFFSET NOT NULL,
    token_id BIGINT NOT NULL,
    CONSTRAINT token_blacklist_blacklistedtoken_pkey PRIMARY KEY (id),
    CONSTRAINT token_blacklist_blacklistedtoken_token_id_key UNIQUE (token_id),
    CONSTRAINT token_blacklist_blacklistedtoken_token_id_3cc7fe56_fk
        FOREIGN KEY (token_id) REFERENCES dbo.token_blacklist_outstandingtoken (id)
);

-- drug_administrations (depends: users, medication_requests)
CREATE TABLE dbo.drug_administrations (
    id UNIQUEIDENTIFIER NOT NULL,
    administer_datetime DATETIMEOFFSET NOT NULL,
    route NVARCHAR(50) NULL,
    site NVARCHAR(255) NULL,
    note NVARCHAR(MAX) NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    administered_by_id BIGINT NULL,
    medication_request_id UNIQUEIDENTIFIER NOT NULL,
    CONSTRAINT drug_administrations_pkey PRIMARY KEY (id),
    CONSTRAINT drug_administrations_administered_by_id_054e64b6_fk_users_id
        FOREIGN KEY (administered_by_id) REFERENCES dbo.users (id),
    CONSTRAINT drug_administrations_medication_request_id_7c43df4f_fk_medication_requests_id
        FOREIGN KEY (medication_request_id) REFERENCES dbo.medication_requests (id)
);

-- imaging_studies (depends: encounters)
CREATE TABLE dbo.imaging_studies (
    id UNIQUEIDENTIFIER NOT NULL,
    study_uid NVARCHAR(255) NOT NULL,
    modality NVARCHAR(20) NULL,
    description NVARCHAR(MAX) NULL,
    performed_datetime DATETIMEOFFSET NULL,
    imaging_series_id NVARCHAR(255) NULL,
    body_site NVARCHAR(255) NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    encounter_id UNIQUEIDENTIFIER NULL,
    CONSTRAINT imaging_studies_pkey PRIMARY KEY (id),
    CONSTRAINT imaging_studies_study_uid_key UNIQUE (study_uid),
    CONSTRAINT imaging_studies_encounter_id_2508551b_fk_encounters_id
        FOREIGN KEY (encounter_id) REFERENCES dbo.encounters (id)
);

-- imaging_instances (depends: imaging_studies)
CREATE TABLE dbo.imaging_instances (
    id UNIQUEIDENTIFIER NOT NULL,
    sop_instance_uid NVARCHAR(255) NOT NULL,
    instance_number INT NULL,
    file_url NVARCHAR(1024) NULL,
    frame_time FLOAT NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    imaging_study_id UNIQUEIDENTIFIER NOT NULL,
    CONSTRAINT imaging_instances_pkey PRIMARY KEY (id),
    CONSTRAINT imaging_instances_sop_instance_uid_key UNIQUE (sop_instance_uid),
    CONSTRAINT imaging_instances_instance_number_check CHECK (instance_number IS NULL OR instance_number >= 0),
    CONSTRAINT imaging_instances_imaging_study_id_95bdd56d_fk_imaging_studies_id
        FOREIGN KEY (imaging_study_id) REFERENCES dbo.imaging_studies (id)
);

-- lab_test_orders (depends: encounters, doctor_profiles)
CREATE TABLE dbo.lab_test_orders (
    id UNIQUEIDENTIFIER NOT NULL,
    test_code NVARCHAR(100) NULL,
    test_name NVARCHAR(255) NOT NULL,
    order_datetime DATETIMEOFFSET NOT NULL,
    status NVARCHAR(20) NOT NULL,
    specimen_type NVARCHAR(100) NULL,
    sample_id NVARCHAR(255) NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    encounter_id UNIQUEIDENTIFIER NOT NULL,
    performer_id UNIQUEIDENTIFIER NULL,
    CONSTRAINT lab_test_orders_pkey PRIMARY KEY (id),
    CONSTRAINT lab_test_orders_encounter_id_51857b01_fk_encounters_id
        FOREIGN KEY (encounter_id) REFERENCES dbo.encounters (id),
    CONSTRAINT lab_test_orders_performer_id_e9f94110_fk_doctor_profiles_id
        FOREIGN KEY (performer_id) REFERENCES dbo.doctor_profiles (id)
);

-- lab_test_results (depends: users, lab_test_orders)
CREATE TABLE dbo.lab_test_results (
    id UNIQUEIDENTIFIER NOT NULL,
    result_datetime DATETIMEOFFSET NOT NULL,
    value_numeric DECIMAL(12,6) NULL,
    value_text NVARCHAR(MAX) NULL,
    unit NVARCHAR(50) NULL,
    reference_range NVARCHAR(100) NULL,
    interpretation NVARCHAR(50) NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    acquired_by_id BIGINT NULL,
    lab_test_order_id UNIQUEIDENTIFIER NOT NULL,
    CONSTRAINT lab_test_results_pkey PRIMARY KEY (id),
    CONSTRAINT lab_test_results_acquired_by_id_6d2a0197_fk_users_id
        FOREIGN KEY (acquired_by_id) REFERENCES dbo.users (id),
    CONSTRAINT lab_test_results_lab_test_order_id_42e25ae3_fk_lab_test_orders_id
        FOREIGN KEY (lab_test_order_id) REFERENCES dbo.lab_test_orders (id)
);

-- observations (depends: encounters)
CREATE TABLE dbo.observations (
    id UNIQUEIDENTIFIER NOT NULL,
    code NVARCHAR(100) NULL,
    display NVARCHAR(255) NULL,
    value_numeric DECIMAL(12,6) NULL,
    value_text NVARCHAR(MAX) NULL,
    unit NVARCHAR(50) NULL,
    interpretation NVARCHAR(50) NULL,
    performed_datetime DATETIMEOFFSET NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    encounter_id UNIQUEIDENTIFIER NOT NULL,
    CONSTRAINT observations_pkey PRIMARY KEY (id),
    CONSTRAINT observations_encounter_id_3706f7b4_fk_encounters_id
        FOREIGN KEY (encounter_id) REFERENCES dbo.encounters (id)
);

-- procedures (depends: encounters, doctor_profiles)
CREATE TABLE dbo.procedures (
    id UNIQUEIDENTIFIER NOT NULL,
    code NVARCHAR(100) NULL,
    display NVARCHAR(255) NOT NULL,
    performed_datetime DATETIMEOFFSET NULL,
    outcome NVARCHAR(MAX) NULL,
    created_at DATETIMEOFFSET NOT NULL,
    updated_at DATETIMEOFFSET NOT NULL,
    encounter_id UNIQUEIDENTIFIER NOT NULL,
    practitioner_id UNIQUEIDENTIFIER NULL,
    CONSTRAINT procedures_pkey PRIMARY KEY (id),
    CONSTRAINT procedures_encounter_id_1b69e020_fk_encounters_id
        FOREIGN KEY (encounter_id) REFERENCES dbo.encounters (id),
    CONSTRAINT procedures_practitioner_id_151cc6f6_fk_doctor_profiles_id
        FOREIGN KEY (practitioner_id) REFERENCES dbo.doctor_profiles (id)
);

-- audit_logs (depends: users)
CREATE TABLE dbo.audit_logs (
    id UNIQUEIDENTIFIER NOT NULL,
    action NVARCHAR(255) NOT NULL,
    entity_name NVARCHAR(255) NOT NULL,
    entity_id UNIQUEIDENTIFIER NULL,
    [timestamp] DATETIMEOFFSET NOT NULL,
    description NVARCHAR(MAX) NULL,
    user_id BIGINT NULL,
    CONSTRAINT audit_logs_pkey PRIMARY KEY (id),
    CONSTRAINT audit_logs_user_id_752b0e2b_fk_users_id
        FOREIGN KEY (user_id) REFERENCES dbo.users (id)
);

GO

-- =============================================================================
-- INDEXES (excluding PostgreSQL-specific varchar_pattern_ops / btree)
-- =============================================================================

CREATE INDEX audit_logs_user_id_752b0e2b ON dbo.audit_logs (user_id);
CREATE INDEX auth_group_permissions_group_id_b120cbf9 ON dbo.auth_group_permissions (group_id);
CREATE INDEX auth_group_permissions_permission_id_84c5c92e ON dbo.auth_group_permissions (permission_id);
CREATE INDEX auth_permission_content_type_id_2f476e4b ON dbo.auth_permission (content_type_id);
CREATE INDEX diagnoses_encounter_id_76456aea ON dbo.diagnoses (encounter_id);
CREATE INDEX django_admin_log_content_type_id_c4bce8eb ON dbo.django_admin_log (content_type_id);
CREATE INDEX django_admin_log_user_id_c564eba6 ON dbo.django_admin_log (user_id);
CREATE INDEX django_session_expire_date_a5c62663 ON dbo.django_session (expire_date);
CREATE INDEX doctor_profiles_affiliated_institution_id_3d6f9d5c ON dbo.doctor_profiles (affiliated_institution_id);
CREATE INDEX drug_administrations_administered_by_id_054e64b6 ON dbo.drug_administrations (administered_by_id);
CREATE INDEX drug_administrations_medication_request_id_7c43df4f
    ON dbo.drug_administrations (medication_request_id);
CREATE INDEX encounters_clinician_id_3f02e877 ON dbo.encounters (clinician_id);
CREATE INDEX encounters_institution_id_7d897322 ON dbo.encounters (institution_id);
CREATE INDEX encounters_patient_id_f9d0c6b6 ON dbo.encounters (patient_id);
CREATE INDEX encounters_patient_6aafc3_idx ON dbo.encounters (patient_id, start_datetime DESC);
CREATE INDEX encounters_start_d_29eca3_idx ON dbo.encounters (start_datetime DESC);
CREATE INDEX encounters_status_4cb8b3_idx ON dbo.encounters (status, start_datetime DESC);
CREATE INDEX imaging_instances_imaging_study_id_95bdd56d ON dbo.imaging_instances (imaging_study_id);
CREATE INDEX imaging_studies_encounter_id_2508551b ON dbo.imaging_studies (encounter_id);
CREATE INDEX lab_test_or_encount_f3324f_idx ON dbo.lab_test_orders (encounter_id, order_datetime DESC);
CREATE INDEX lab_test_or_order_d_911709_idx ON dbo.lab_test_orders (order_datetime DESC);
CREATE INDEX lab_test_or_status_a2fde1_idx ON dbo.lab_test_orders (status, order_datetime DESC);
CREATE INDEX lab_test_orders_encounter_id_51857b01 ON dbo.lab_test_orders (encounter_id);
CREATE INDEX lab_test_orders_performer_id_e9f94110 ON dbo.lab_test_orders (performer_id);
CREATE INDEX lab_test_re_lab_tes_c30511_idx ON dbo.lab_test_results (lab_test_order_id, result_datetime DESC);
CREATE INDEX lab_test_re_result__f1b5c6_idx ON dbo.lab_test_results (result_datetime DESC);
CREATE INDEX lab_test_results_acquired_by_id_6d2a0197 ON dbo.lab_test_results (acquired_by_id);
CREATE INDEX lab_test_results_lab_test_order_id_42e25ae3 ON dbo.lab_test_results (lab_test_order_id);
CREATE INDEX medication_requests_encounter_id_c6590459 ON dbo.medication_requests (encounter_id);
CREATE INDEX medication_requests_prescriber_id_604cf30b ON dbo.medication_requests (prescriber_id);
CREATE INDEX observations_encounter_id_3706f7b4 ON dbo.observations (encounter_id);
CREATE INDEX patient_pro_created_33e5ab_idx ON dbo.patient_profiles (created_at DESC);
CREATE INDEX patient_profiles_primary_physician_id_bfcc64d1 ON dbo.patient_profiles (primary_physician_id);
CREATE INDEX procedures_encounter_id_1b69e020 ON dbo.procedures (encounter_id);
CREATE INDEX procedures_practitioner_id_151cc6f6 ON dbo.procedures (practitioner_id);
CREATE INDEX token_blacklist_outstandingtoken_user_id_83bc629a ON dbo.token_blacklist_outstandingtoken (user_id);
CREATE INDEX users_groups_group_id_2f3517aa ON dbo.users_groups (group_id);
CREATE INDEX users_groups_user_id_f500bee5 ON dbo.users_groups (user_id);
CREATE INDEX users_user_permissions_permission_id_6d08dcd2 ON dbo.users_user_permissions (permission_id);
CREATE INDEX users_user_permissions_user_id_92473840 ON dbo.users_user_permissions (user_id);

GO
