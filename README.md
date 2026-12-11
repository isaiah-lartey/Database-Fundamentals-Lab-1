# Bright Path Tutoring Centre: Data Foundation

A PostgreSQL database and a small Java (JDBC) data-access layer for a one-to-one tutoring centre. It answers the centre's business questions, **refuses to double-book a tutor**, and keeps the history of every session, reschedule and rate change.

Built for the Database Fundamentals applied lab.

## What it does

- Models students, guardians, tutors, subjects and sessions, in third normal form.
- Makes the key rule true by design: **a tutor can never be booked twice in the same slot.** The database refuses it; the application cannot forget.
- Keeps history: every reschedule, every status change, every rate change (who and when), and the rate actually charged on each session.
- Already supports group sessions (one tutor, several students) with no schema change.
- Provides a Java DAO layer (create, read, update, delete) for `Tutor` and `Student`, using parameterised queries only.

## Repo map

| Path | What is in it |
|---|---|
| `MODEL.md` | Conceptual and logical ERDs, referential actions, and the **ambiguity log** (every unclear point in the brief and the decision made). Start here. |
| `RATIONALE.md` | Design reasoning: normalisation, the double-booking rule, history, group sessions, notes (relational vs document), the improvement, known limits. |
| `sql/schema.sql` | Physical schema (DDL). Re-runnable: drops and recreates everything. |
| `sql/seed.sql` | Seed data from `data/*.csv`, cleaned. |
| `sql/queries.sql` | Answers to the five business questions, each with a one-line note. |
| `sql/improvement.sql` | The `v_session_audit` view (one improvement beyond the brief). |
| `docs/` | Saved proof output: constraint refusals, query results, view result. |
| `data/` | The original messy CSV exports (read-only reference). |
| `BUSINESS_QUESTIONS.md` | The questions and the must-never rule the database is checked against. |
| `src/main/java/com/brightpath/dao/` | DAO layer: interfaces, JDBC implementations, `JdbcRunner`, exceptions. |
| `src/main/java/com/brightpath/model/` | `Student` and `Tutor` records. |
| `src/main/java/com/brightpath/Demo.java` | Runnable demo of full CRUD plus the refusals. |
| `src/test/java/` | JUnit 5 tests (integration tests need the seeded database). |

## Requirements

- PostgreSQL 16 or newer (the `btree_gist` extension must be available; it ships with standard Postgres)
- Java 21 and Maven 3.9+
- `psql` (for running the SQL files)
- Docker (optional, the quickest way to get Postgres)

## Setup

### 1. Start PostgreSQL

With Docker:

```bash
docker run --name labdb -e POSTGRES_PASSWORD=lab -e POSTGRES_DB=bright_path \
  -p 5432:5432 -d postgres:17
```

Without Docker, create a database called `bright_path` on your own server.

### 2. Load schema, seed, improvement

**With Docker (the way the lab is run):**

```bash
docker exec -it labdb psql -U postgres -c "DROP DATABASE IF EXISTS bright_path;"
docker exec -it labdb psql -U postgres -c "CREATE DATABASE bright_path;"
docker cp sql/. labdb:/tmp/sql/

MSYS_NO_PATHCONV=1 docker exec -i labdb psql -U postgres -d bright_path -v ON_ERROR_STOP=1 -f /tmp/sql/schema.sql
MSYS_NO_PATHCONV=1 docker exec -i labdb psql -U postgres -d bright_path -v ON_ERROR_STOP=1 -f /tmp/sql/seed.sql
MSYS_NO_PATHCONV=1 docker exec -i labdb psql -U postgres -d bright_path -v ON_ERROR_STOP=1 -f /tmp/sql/improvement.sql
```

**With local `psql`:** the same three `-f` calls against `localhost:5432`, database `bright_path`.

```bash
export PGPASSWORD=lab
psql -h localhost -U postgres -d bright_path -v ON_ERROR_STOP=1 -f sql/schema.sql
psql -h localhost -U postgres -d bright_path -v ON_ERROR_STOP=1 -f sql/seed.sql
psql -h localhost -U postgres -d bright_path -v ON_ERROR_STOP=1 -f sql/improvement.sql
```

`schema.sql` drops and recreates all tables, so it is safe to re-run for a clean slate.

### 3. Run the business queries

```bash
psql -h localhost -U postgres -d bright_path -f sql/queries.sql
```

### 4. Expected query answers

| Q | Result |
|---|---|
| Q1 | Mr Adjei 13, Mr Tetteh 12, Ms Bonsu 7, Ms Owusu 0 |
| Q2 | English 700, Science 620, French 440, Maths 340 |
| Q3 | Selorm Agbeko (2 cancelled, 2 no-shows) |
| Q4 | Session 38: 12 → 13 → 19 Feb, rate 60 |
| Q5 | Kojo Mensah on 2025-02-10 → 60 |

Full output: `docs/query-results.txt`.

### 5. Java DAO layer

```bash
cp .env.example .env
set -a; source .env; set +a
mvn -q test          # 31 tests
mvn -q org.codehaus.mojo:exec-maven-plugin:3.5.0:java          
```

- `.env` is gitignored; `.env.example` is committed with placeholders.

- `Demo` uses `System.out.println` for demo narration only — not production logging. Tests run against the seeded database from Steps 1–2; each test cleans up its own rows via `@AfterEach`, so the seed state is preserved between runs.

### 6. Prove the constraints refuse

`docs/refusal.txt` records all eight tests. Quick repro (exact-slot double-booking):

```bash
docker exec -i labdb psql -U postgres -d bright_path -a <<'SQL'
INSERT INTO session (tutor_id, subject_id, start_time, duration_min, status)
SELECT tutor_id, subject_id, start_time, duration_min, status
FROM session WHERE session_id = 39;
SQL
```

Expected: `ERROR: duplicate key value violates unique constraint "one_booking_per_tutor_slot"`.

### 7. Optional: coverage and mutation testing

```bash
mvn jacoco:report             # coverage report at target/site/jacoco/index.html
mvn pitest:mutationCoverage   # mutation tests
```

## Design in one page
- **3NF** throughout — `MODEL.md §Third normal form`.
- **Double-booking** blocked three ways: partial `UNIQUE`, `EXCLUDE` on ranges, capacity trigger on `session_student`.
- **History**: `rate_change`, `session_reschedule`, `session_change`, frozen `rate_charged`.
- **Group sessions** absorbed via `session_student`; capacity defaults to 1.
- **Notes** in a relational table — reasoning in `RATIONALE.md §5`.
- **Improvement**: `v_session_audit` — one-row-per-student audit trail.

## Known limits

`RATIONALE.md §8`. Short version: `changed_by` is the DB role, not a staff member; `session_student` edits are unaudited; `tutor_subject` recorded, not enforced.

