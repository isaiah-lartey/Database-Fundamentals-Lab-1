-- Bright Path Tutoring Centre: physical schema (PostgreSQL 17)
-- Matches MODEL.md. Re-runnable: drops and recreates everything.
-- Referential actions are RESTRICT throughout: history settles billing disputes,
-- so nothing with history may be deleted. People are removed with is_active = FALSE.

BEGIN;

CREATE EXTENSION IF NOT EXISTS btree_gist;  -- lets EXCLUDE mix "=" on tutor_id with "&&" on a time range

-- The CASCADE below only drops the tables; it is not a foreign-key action.
DROP TABLE IF EXISTS progress_note, session_change, session_reschedule, session_student,
    session, rate_change, tutor_subject, guardian_student,
    subject, tutor, student, guardian CASCADE;

-- Drop trigger functions so the file re-runs cleanly (triggers drop with their tables).
DROP FUNCTION IF EXISTS enforce_session_capacity() CASCADE;
DROP FUNCTION IF EXISTS log_session_change() CASCADE;
DROP FUNCTION IF EXISTS prevent_capacity_below_enrolled() CASCADE;

CREATE TABLE guardian (
    guardian_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name        TEXT    NOT NULL,
    phone       TEXT    NOT NULL,
    -- Stored lowercase so TETTEH.G@ and tetteh.g@ cannot become two guardians.
    email       TEXT    NOT NULL UNIQUE CHECK (email = lower(email)),
    is_active   BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE student (
    student_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name       TEXT    NOT NULL,
    is_active  BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE tutor (
    tutor_id  INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name      TEXT    NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE subject (
    subject_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name       TEXT NOT NULL UNIQUE
);

-- A student can have several guardians and a guardian several students (siblings).
CREATE TABLE guardian_student (
    guardian_id INT NOT NULL REFERENCES guardian (guardian_id) ON DELETE RESTRICT,
    student_id  INT NOT NULL REFERENCES student  (student_id)  ON DELETE RESTRICT,
    PRIMARY KEY (guardian_id, student_id)
);

-- Recorded, not enforced: 18 of 41 historical sessions use a subject outside the listed ones.
CREATE TABLE tutor_subject (
    tutor_id   INT NOT NULL REFERENCES tutor   (tutor_id)   ON DELETE RESTRICT,
    subject_id INT NOT NULL REFERENCES subject (subject_id) ON DELETE RESTRICT,
    PRIMARY KEY (tutor_id, subject_id)
);

-- Full rate history per student. The first row is the initial rate (old_rate NULL).
-- Rate on a date = latest row with effective_from <= that date.
CREATE TABLE rate_change (
    rate_change_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id     INT           NOT NULL REFERENCES student (student_id) ON DELETE RESTRICT,
    old_rate       NUMERIC(8,2)  CHECK (old_rate >= 0),
    new_rate       NUMERIC(8,2)  NOT NULL CHECK (new_rate >= 0),
    effective_from DATE          NOT NULL,
    changed_by     TEXT          NOT NULL,
    changed_at     TIMESTAMPTZ   NOT NULL DEFAULT now(),
    UNIQUE (student_id, effective_from),  -- one rate per student per day
    UNIQUE (student_id, rate_change_id)
);

-- One row per tutor slot. A group session is one row here with many session_student rows.
CREATE TABLE session (
    session_id   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tutor_id     INT       NOT NULL REFERENCES tutor   (tutor_id)   ON DELETE RESTRICT,
    subject_id   INT       NOT NULL REFERENCES subject (subject_id) ON DELETE RESTRICT,
    start_time   TIMESTAMP NOT NULL,
    duration_min INT       NOT NULL CHECK (duration_min > 0),
    status       TEXT      NOT NULL DEFAULT 'SCHEDULED'
                 CHECK (status IN ('SCHEDULED', 'COMPLETED', 'CANCELLED')),
    -- One-to-one sessions have capacity 1; group sessions set it higher.
    capacity     INT       NOT NULL DEFAULT 1 CHECK (capacity >= 1)
);

-- THE RULE: a tutor can never be booked twice in the same slot. Only CANCELLED frees a slot.
-- 1) Exact same start time:
CREATE UNIQUE INDEX one_booking_per_tutor_slot
    ON session (tutor_id, start_time)
    WHERE status IN ('SCHEDULED', 'COMPLETED');

-- 2) Overlapping time ranges (e.g. 15:00-16:30 and 15:15-16:15):
ALTER TABLE session ADD CONSTRAINT no_tutor_overlap
    EXCLUDE USING gist (
        tutor_id WITH =,
        tsrange(start_time, start_time + duration_min * INTERVAL '1 minute') WITH &&
    )
    WHERE (status IN ('SCHEDULED', 'COMPLETED'));

-- Who took part in a session, and what each student was charged.
-- rate_charged is a frozen snapshot so a later correction to rate_change cannot rewrite a past bill.
CREATE TABLE session_student (
    session_id     INT          NOT NULL REFERENCES session     (session_id)     ON DELETE RESTRICT,
    student_id     INT          NOT NULL REFERENCES student     (student_id)     ON DELETE RESTRICT,
    attendance     TEXT         NOT NULL DEFAULT 'PENDING'      CHECK (attendance IN ('PENDING', 'ATTENDED', 'NO_SHOW', 'CANCELLED')),
    rate_change_id INT NOT NULL,
    rate_charged   NUMERIC(8,2) NOT NULL CHECK (rate_charged >= 0),
    PRIMARY KEY (session_id, student_id),
    FOREIGN KEY (student_id, rate_change_id)
        REFERENCES rate_change (student_id, rate_change_id) ON DELETE RESTRICT
);

-- Every move of a session's start time: from, to, why, who, when.
-- Written by the log_session_change trigger on session.start_time UPDATE.
CREATE TABLE session_reschedule (
    session_reschedule_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    session_id            INT         NOT NULL REFERENCES session (session_id) ON DELETE RESTRICT,
    from_start_time       TIMESTAMP   NOT NULL,
    to_start_time         TIMESTAMP   NOT NULL,
    reason                TEXT,
    changed_by            TEXT        NOT NULL,
    changed_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (from_start_time <> to_start_time)
);

-- Audit for any other field (e.g. status). Time moves live in session_reschedule.
CREATE TABLE session_change (
    session_change_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    session_id        INT         NOT NULL REFERENCES session (session_id) ON DELETE RESTRICT,
    field_changed     TEXT        NOT NULL CHECK (field_changed <> 'start_time'),
    old_value         TEXT,
    new_value         TEXT,
    changed_by        TEXT        NOT NULL,
    changed_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- At most one note per student per session, and only for a student who was in that session.
CREATE TABLE progress_note (
    session_id INT         NOT NULL,
    student_id INT         NOT NULL,
    author     TEXT        NOT NULL,
    written_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    body       TEXT        NOT NULL,
    PRIMARY KEY (session_id, student_id),
    FOREIGN KEY (session_id, student_id)
        REFERENCES session_student (session_id, student_id) ON DELETE RESTRICT
);

-- Capacity: refuse a session_student row once the session is full.
-- The row lock on session serialises concurrent inserts, so two concurrent
-- enrolments cannot both pass the count check.
CREATE FUNCTION enforce_session_capacity() RETURNS TRIGGER AS $$
DECLARE
    cap      INT;
    enrolled INT;
BEGIN
    SELECT capacity INTO cap FROM session WHERE session_id = NEW.session_id FOR UPDATE;
    SELECT COUNT(*) INTO enrolled FROM session_student WHERE session_id = NEW.session_id;
    IF enrolled >= cap THEN
        RAISE EXCEPTION 'session % is at capacity %', NEW.session_id, cap
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END $$ LANGUAGE plpgsql;

CREATE TRIGGER session_capacity_check
BEFORE INSERT ON session_student
FOR EACH ROW EXECUTE FUNCTION enforce_session_capacity();

-- Audit: log changes on a session.
--   status change      -> session_change row
--   start_time change  -> session_reschedule row (from, to, who, when)
-- current_user is the DB role, not the app user; see RATIONALE.
CREATE FUNCTION log_session_change() RETURNS TRIGGER AS $$
BEGIN
    IF OLD.status IS DISTINCT FROM NEW.status THEN
        INSERT INTO session_change (session_id, field_changed, old_value, new_value, changed_by, changed_at)
        VALUES (NEW.session_id, 'status', OLD.status, NEW.status, current_user::text, now());
    END IF;
    IF OLD.start_time IS DISTINCT FROM NEW.start_time THEN
        INSERT INTO session_reschedule (session_id, from_start_time, to_start_time, changed_by, changed_at)
        VALUES (NEW.session_id, OLD.start_time, NEW.start_time, current_user::text, now());
    END IF;
    RETURN NEW;
END $$ LANGUAGE plpgsql;

CREATE TRIGGER session_status_audit
AFTER UPDATE ON session
FOR EACH ROW EXECUTE FUNCTION log_session_change();

-- Capacity floor: refuse lowering session.capacity below the enrolled count.
CREATE FUNCTION prevent_capacity_below_enrolled() RETURNS TRIGGER AS $$
DECLARE
    enrolled INT;
BEGIN
    IF NEW.capacity < OLD.capacity THEN
        SELECT COUNT(*) INTO enrolled FROM session_student WHERE session_id = NEW.session_id;
        IF NEW.capacity < enrolled THEN
            RAISE EXCEPTION 'session % has % enrolled; capacity cannot go below that', NEW.session_id, enrolled
                USING ERRCODE = 'check_violation';
        END IF;
    END IF;
    RETURN NEW;
END $$ LANGUAGE plpgsql;

CREATE TRIGGER session_capacity_floor
BEFORE UPDATE ON session
FOR EACH ROW EXECUTE FUNCTION prevent_capacity_below_enrolled();

COMMIT;