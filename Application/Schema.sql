CREATE TYPE user_role AS ENUM ('RoleAdmin', 'RoleTeacher', 'RoleStudent');

CREATE TABLE users (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY NOT NULL,
    name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    role user_role NOT NULL,
    failed_login_attempts INT NOT NULL DEFAULT 0,
    locked_at TIMESTAMP WITH TIME ZONE
);

CREATE TABLE students (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY NOT NULL,
    user_id UUID UNIQUE,
    name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    enrollment_number TEXT NOT NULL UNIQUE,
    confidential_note_encrypted TEXT,
    CONSTRAINT students_ref_user_id FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE NO ACTION
);

-- 4. Tabela de cursos
CREATE TABLE courses (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY NOT NULL,
    name TEXT NOT NULL,
    code TEXT NOT NULL UNIQUE,
workload INT NOT NULL);

CREATE TABLE subjects (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY NOT NULL,
    course_id UUID NOT NULL,
    name TEXT NOT NULL,
    code TEXT NOT NULL UNIQUE,
    workload INT NOT NULL,
    CONSTRAINT subjects_workload_positive CHECK (workload > 0),
    CONSTRAINT subjects_ref_course_id
        FOREIGN KEY (course_id) REFERENCES courses (id) ON DELETE NO ACTION
);

CREATE INDEX subjects_course_id_index ON subjects (course_id);

-- 5. Tipo para situação da matrícula
-- 'inactive' (Inativa): matrícula desativada, por exemplo com notas e que não
-- pode ser excluída. Fica oculta para o estudante; Admin e professores veem.
CREATE TYPE enrollment_status AS ENUM (
    'active',
    'suspended',
    'completed',
    'inactive'
);

-- 5b. Períodos letivos semestrais (ex.: 2026.1, 2026.2)
CREATE TABLE academic_periods (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY NOT NULL,
    name TEXT NOT NULL UNIQUE,
    starts_on DATE NOT NULL,
    ends_on DATE NOT NULL,
    CONSTRAINT academic_periods_dates_order CHECK (ends_on > starts_on)
);

-- 6. Tabela de matrículas
-- academic_period_id é opcional: matrículas anteriores aos períodos ficam sem período.
CREATE TABLE enrollments (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY NOT NULL,
    student_id UUID NOT NULL,
    subject_id UUID NOT NULL,
    enrollment_date DATE NOT NULL DEFAULT CURRENT_DATE,
    status enrollment_status NOT NULL DEFAULT 'active',
    academic_period_id UUID,

    CONSTRAINT enrollments_ref_academic_period_id
        FOREIGN KEY (academic_period_id)
        REFERENCES academic_periods (id)
        ON DELETE NO ACTION,

    CONSTRAINT enrollments_ref_student_id
        FOREIGN KEY (student_id)
        REFERENCES students (id)
        ON DELETE NO ACTION,

    CONSTRAINT enrollments_ref_subject_id
        FOREIGN KEY (subject_id)
        REFERENCES subjects (id)
        ON DELETE NO ACTION
);

-- 7. Índices das matrículas
CREATE INDEX enrollments_student_id_index
    ON enrollments (student_id);

CREATE INDEX enrollments_subject_id_index
    ON enrollments (subject_id);

CREATE INDEX enrollments_academic_period_id_index
    ON enrollments (academic_period_id);

-- Um estudante cursa a disciplina uma vez por período; pode refazê-la em outro.
-- NULLS NOT DISTINCT: sem período também conta como o mesmo "período".
CREATE UNIQUE INDEX enrollments_unique_student_subject_period
    ON enrollments (student_id, subject_id, academic_period_id) NULLS NOT DISTINCT;

-- 8. Tabela de notas
CREATE TABLE grades (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY NOT NULL,
    enrollment_id UUID NOT NULL,
    assessment_name TEXT NOT NULL,
    score NUMERIC(5,2) NOT NULL,
    weight NUMERIC(5,2) NOT NULL,

    CONSTRAINT grades_ref_enrollment_id
        FOREIGN KEY (enrollment_id)
        REFERENCES enrollments (id)
        ON DELETE NO ACTION
);
-- 9. Índice das notas
CREATE INDEX grades_enrollment_id_index
    ON grades (enrollment_id);

CREATE TABLE teachers (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY NOT NULL,
    user_id UUID UNIQUE,
    name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    registration_number TEXT NOT NULL UNIQUE,
    specialization TEXT,
    CONSTRAINT teachers_ref_user_id
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE NO ACTION
);

-- IHP 1.6: parenthesize each comparison joined by AND, and use one
-- ADD CONSTRAINT per ALTER TABLE. PostgreSQL accepts the shorter syntax,
-- but the IHP schema parser rejects it. Preserve both business rules.
ALTER TABLE grades
    ADD CONSTRAINT grades_score_range CHECK ((score >= 0) AND (score <= 10));
ALTER TABLE grades
    ADD CONSTRAINT grades_weight_positive CHECK ((weight > 0) AND (weight <> 'NaN'::numeric));



-- Campos usados pelo createSessionAction nativo do IHP 1.6 para bloqueio
-- temporario por tentativas invalidas. Nao altera hashes, roles ou IDs.



-- Um vinculo significa permissao para consultar a disciplina e seus alunos
-- e criar/editar avaliacoes das matriculas comprovadamente nessa disciplina.
-- Apenas Admin pode conceder ou revogar esses vinculos.
CREATE TABLE teacher_subjects (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY NOT NULL,
    teacher_id UUID NOT NULL,
    subject_id UUID NOT NULL,
    CONSTRAINT teacher_subjects_unique_teacher_subject
        UNIQUE (teacher_id, subject_id),
    CONSTRAINT teacher_subjects_ref_teacher_id
        FOREIGN KEY (teacher_id) REFERENCES teachers (id) ON DELETE NO ACTION,
    CONSTRAINT teacher_subjects_ref_subject_id
        FOREIGN KEY (subject_id) REFERENCES subjects (id) ON DELETE NO ACTION
);

-- UNIQUE ja cobre buscas por teacher_id; indice separado para subject_id.
CREATE INDEX teacher_subjects_subject_id_index ON teacher_subjects (subject_id);

-- Nao cria contas, senhas ou permissoes; nao migra matriculas por curso.

-- Frequência: cada chamada (aula) pertence a uma disciplina e registra
-- presença ou falta de cada matrícula. Sem exclusões em cascata: o controller
-- remove as presenças da chamada antes de removê-la.
CREATE TABLE class_sessions (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY NOT NULL,
    subject_id UUID NOT NULL,
    class_date DATE NOT NULL,
    topic TEXT,
    CONSTRAINT class_sessions_ref_subject_id
        FOREIGN KEY (subject_id) REFERENCES subjects (id) ON DELETE NO ACTION
);

CREATE INDEX class_sessions_subject_id_index ON class_sessions (subject_id);

CREATE TABLE attendances (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY NOT NULL,
    class_session_id UUID NOT NULL,
    enrollment_id UUID NOT NULL,
    present BOOLEAN NOT NULL,
    CONSTRAINT attendances_unique_session_enrollment
        UNIQUE (class_session_id, enrollment_id),
    CONSTRAINT attendances_ref_class_session_id
        FOREIGN KEY (class_session_id) REFERENCES class_sessions (id) ON DELETE NO ACTION,
    CONSTRAINT attendances_ref_enrollment_id
        FOREIGN KEY (enrollment_id) REFERENCES enrollments (id) ON DELETE NO ACTION
);

-- UNIQUE ja cobre buscas por class_session_id; indice separado para enrollment_id.
CREATE INDEX attendances_enrollment_id_index ON attendances (enrollment_id);
