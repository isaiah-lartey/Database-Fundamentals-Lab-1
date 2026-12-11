# Bright Path Tutoring Centre: Data Model

Naming: singular `snake_case` tables, `<table>_id` primary keys, `UPPER_CASE` status values.

## Conceptual ERD

```mermaid
erDiagram
    GUARDIAN }o--|{ STUDENT : "is responsible for"
    STUDENT ||--o{ RATE_CHANGE : "is charged under"
    STUDENT }o--o{ SESSION : "attends"
    TUTOR ||--o{ SESSION : "teaches"
    SUBJECT ||--o{ SESSION : "is about"
    TUTOR }o--o{ SUBJECT : "can teach"
    SESSION ||--o{ SESSION_RESCHEDULE : "is moved by"
    SESSION ||--o{ PROGRESS_NOTE : "produces"
    STUDENT ||--o{ PROGRESS_NOTE : "is about"
```

## Logical ERD

```mermaid
erDiagram
    guardian ||--o{ guardian_student : "is responsible for"
    student ||--o{ guardian_student : "has"
    student ||--o{ rate_change : "is charged under"
    student ||--o{ session_student : "attends"
    session ||--o{ session_student : "has"
    tutor ||--o{ session : "teaches"
    subject ||--o{ session : "is about"
    tutor ||--o{ tutor_subject : "can teach"
    subject ||--o{ tutor_subject : "is taught by"
    session ||--o{ session_reschedule : "is moved by"
    session ||--o{ session_change : "is audited by"
    rate_change ||--o{ session_student : "applied to"
    session_student ||--o| progress_note : "has"

    guardian {
        int guardian_id PK
        text name
        text phone
        text email "UNIQUE, lowercase"
        boolean is_active
    }
    student {
        int student_id PK
        text name
        boolean is_active
    }
    guardian_student {
        int guardian_id PK,FK
        int student_id PK,FK
    }
    tutor {
        int tutor_id PK
        text name
        boolean is_active
    }
    subject {
        int subject_id PK
        text name "UNIQUE"
    }
    tutor_subject {
        int tutor_id PK,FK
        int subject_id PK,FK
    }
    session {
        int session_id PK
        int tutor_id FK
        int subject_id FK
        timestamp start_time
        int duration_min
        text status "SCHEDULED, COMPLETED, CANCELLED"
        int capacity "CHECK >= 1, DEFAULT 1 (one-to-one)"
    }
    session_student {
        int session_id PK,FK
        int student_id PK,FK
        text attendance "PENDING, ATTENDED, NO_SHOW, CANCELLED"
        int rate_change_id FK
        numeric rate_charged
    }
    session_reschedule {
        int session_reschedule_id PK
        int session_id FK
        timestamp from_start_time
        timestamp to_start_time
        text reason
        text changed_by
        timestamptz changed_at
    }
    session_change {
        int session_change_id PK
        int session_id FK
        text field_changed "e.g. status"
        text old_value
        text new_value
        text changed_by
        timestamptz changed_at
    }
    rate_change {
        int rate_change_id PK
        int student_id FK
        numeric old_rate
        numeric new_rate
        date effective_from
        text changed_by
        timestamptz changed_at
    }
    progress_note {
        int session_id PK,FK
        int student_id PK,FK
        text author
        timestamptz written_at
        text body
    }
```

`progress_note` has `FOREIGN KEY (session_id, student_id) REFERENCES session_student(session_id, student_id)`; a note cannot exist for a student who was not in the session.

`session_change` records changes to fields other than `start_time`; time moves live in `session_reschedule`.

### Third normal form

| Table | Key | Why no partial or transitive dependency remains |
|---|---|---|
| `guardian` | `guardian_id` | name, phone, email, is_active all depend on the guardian |
| `student` | `student_id` | name, is_active depend on the student |
| `tutor` | `tutor_id` | name, is_active depend on the tutor |
| `subject` | `subject_id` | name depends on the subject |
| `guardian_student` | `(guardian_id, student_id)` | no non-key columns |
| `tutor_subject` | `(tutor_id, subject_id)` | no non-key columns |
| `rate_change` | `rate_change_id` | the rate fields depend on the row; `student_id` is the FK. `old_rate` is a deliberate snapshot of the prior rate at write time (section 8 in RATIONALE) |
| `session` | `session_id` | all columns depend on the session |
| `session_student` | `(session_id, student_id)` | attendance and rate fields depend on the pair; `rate_charged` is a deliberate snapshot of the billed rate |
| `session_reschedule` | `session_reschedule_id` | all columns depend on the reschedule row |
| `session_change` | `session_change_id` | all columns depend on the change row |
| `progress_note` | `(session_id, student_id)` | author, written_at, body depend on the pair |

Read aloud:
- A guardian is responsible for zero or more students; a student has one or more guardians (drawn as `|{` for intent; a plain FK cannot enforce a minimum, so it is a modelling statement, not a constraint).
- A tutor teaches zero or more sessions; a session has exactly one tutor. Same for subject.
- A session has zero or more students (none yet when first scheduled; many for a group); a student attends zero or more sessions.
- A student has one or more `rate_change` rows over time (the first is the initial rate); each belongs to exactly one student.
- A session has zero or more reschedules; each reschedule belongs to exactly one session.
- A session-student has zero or one progress note; a note belongs to exactly one session-student.

## Referential actions

All `RESTRICT`. There is no `CASCADE` and no `SET NULL`. Several FK columns are part of a primary key, where `SET NULL` is impossible. People are removed with `is_active = FALSE`. History must outlive staff, students and sessions because it settles billing disputes.

A reschedule updates `session.start_time`. The `session_status_audit` trigger fires and inserts a `session_reschedule` row (`from_start_time = OLD.start_time`, `to_start_time = NEW.start_time`, `changed_by = current_user`, `changed_at = now()`). If the new time conflicts with another session for the same tutor, the `EXCLUDE` constraint fires on the same `UPDATE` and the whole statement rolls back, including the trigger insert.

## Ambiguity log

Ordered by business impact. **H** — breaks the brief's must-never rule, a billing answer, or history. **M** — affects a question or a policy the brief leaves open. **L** — modelling choice with no direct wrong answer.

| # | Impact | What is unclear | Why it is ambiguous (the options) | Decision | Reason |
|---|---|---|---|---|---|
| 1 | H | Can a one-to-one session hold two students? | The tutor-slot constraints stop two **sessions** for one tutor in one slot, but nothing stops a second `session_student` row on a single session — the same "two students in one chair" failure at the row level.<br>• (a) trust the app<br>• (b) enforce in the schema | `session.capacity`, default 1; a trigger on `session_student` insert refuses once `enrolled >= capacity`, with `FOR UPDATE` on the session row so concurrent inserts cannot both pass. | The brief's rule is "a tutor never booked for two students in one slot." Capacity 1 makes one-to-one a schema fact, and capacity > 1 admits group sessions without a rebuild. |
| 2 | H | What counts as "the same slot" for a tutor? | Brief says "same slot" but not whether 15:00–16:30 and 15:15–16:15 clash.<br>• (a) same `start_time` only<br>• (b) overlapping ranges | Both — exact via partial UNIQUE, overlap via EXCLUDE constraint. | A 15-minute overlap is still two students in one chair. |
| 3 | H | Where does the rate that applied to a session live? | • (a) session references a `rate_change` row only<br>• (b) snapshot the number on the session<br>• (c) both | Both — `session_student.rate_change_id` (provenance) and `session_student.rate_charged` (frozen). | Reference alone lets a retroactive edit to `rate_change` rewrite a past bill; the snapshot is what was actually charged. |
| 4 | H | `rate_changes.csv` covers only 2 of 7 students. | Five students have no rate row.<br>• (a) backfill from `sessions.hourly_rate_ghs`<br>• (b) leave null (Q5 unanswerable)<br>• (c) reject the data | Backfill every student with an initial row dated 2025-02-01. | 2025-02-01 is the start of the data; no other change is logged, so the rate is assumed constant until one is. |
| 5 | H | Two COMPLETED sessions for Mr Adjei at 2025-02-25 13:00 (sessions 39, 40). | Both cannot have happened.<br>• (a) delete one<br>• (b) change one's time<br>• (c) flag and pick one to seed | Seed Adwoa's; keep Kojo's as the rejected-insert demo. Flagged for the manager. | The data cannot say which is wrong. A constraint can only be installed once a human resolves the duplicate. |
| 6 | H | Deleting a person or session that has history. | • (a) CASCADE<br>• (b) SET NULL<br>• (c) RESTRICT | RESTRICT everywhere; `is_active = FALSE` for soft-delete. | History settles billing disputes and must outlive staff changes. |
| 7 | M | Does a cancelled session still block the tutor's slot? | • (a) slot stays blocked<br>• (b) slot frees up | Frees up. Only SCHEDULED and COMPLETED hold the slot. | A cancelled session didn't happen; the tutor can be rebooked. |
| 8 | M | What does `rescheduled_from` hold in the export? | Values look like timestamps, not session ids.<br>• (a) FK to another session row<br>• (b) old start time of the same session | Old start time. One session moves; each move is a `session_reschedule` row. | Rows 36, 37, 38 are one lesson spread over three rows — a chain of moves, not three sessions. |
| 9 | M | Is `RESCHEDULED` a session status? | Raw data has it as a status value.<br>• (a) keep as status<br>• (b) treat as an event stored elsewhere | Event — lives in `session_reschedule`. `session.status` is SCHEDULED / COMPLETED / CANCELLED. | A session that moved still has a current state; the move is history, not state. |
| 10 | M | Is a no-show delivered and billed? | Brief is silent. Raw export has `NO_SHOW` as its own status, separate from `COMPLETED`.<br>• (a) count as delivered and bill<br>• (b) store but neither deliver nor bill | Store `status = 'COMPLETED'` with `attendance = 'NO_SHOW'`; the session is not counted as delivered and not billed. | Status says the slot took place; attendance decides whether it counts as delivered and billed. A `NO_SHOW` is stored but neither delivered nor billed. Matches the raw export where `NO_SHOW` was its own status. |
| 11 | M | Do free-form progress notes belong in the relational schema? | Brief: "manager is unsure". Notes vary in shape and length.<br>• (a) TEXT column on session<br>• (b) separate relational table<br>• (c) document store | Separate `progress_note` table, one optional note per student per session, `body` as TEXT. | Postgres TEXT has no practical limit. Notes need the same joins and history as everything else; a second system adds little at this scale. |
| 12 | L | Guardian to student — one-to-many or many-to-many? | Data shows one guardian per student, but siblings and two-parent homes are real.<br>• (a) FK on student<br>• (b) join table | Many-to-many via `guardian_student`. | Absorbs siblings and dual guardianship without a rebuild. |
| 13 | L | Do tutors teach only their listed subjects? | `tutors.csv` lists subjects; 18 of 41 sessions use a subject outside the list.<br>• (a) enforce<br>• (b) record only | Record only, do not enforce. | A constraint would reject real history. |
| 14 | L | How is revenue computed per session? | Brief says rate is hourly; durations may vary.<br>• (a) rate flat per session<br>• (b) rate × duration / 60 | `rate_charged * duration_min / 60`. | The rate is hourly; a 45-minute session should not be billed as a full hour. |
| 15 | L | "Who changed a session and when" — how much to log? | Brief asks this generally, not only for reschedules.<br>• (a) log reschedules only<br>• (b) log every field change | `session_reschedule` for time moves; `session_change` for any other field. | Reschedules have business shape (from, to, reason) a generic log cannot express; other field changes still need who/when. |
| 16 | L | Does a student pay their own hourly rate in a group session? | Brief does not say. Options: <br>• (a) each student pays their normal rate<br>• (b) group sessions are discounted<br>• (c) group sessions are not priced per student | Each student pays their own rate, snapshotted per `session_student.rate_charged`. | The brief says sessions are billed to the family, and the rate history is per student. Group pricing (discounts, splits) would be a new policy, not a schema change; the per-student snapshot is the correct unit whatever the policy becomes. |
| 17 | M | Which rate applies when a session is rescheduled across a rate change? | • (a) rate on the original scheduled date<br>• (b) rate on the delivery date | The rate on the delivery date. | The bill is for the session that finally happened. Abena's session 38 moved from 12 Feb to 19 Feb; her rate changed on 15 Feb (50 → 60). She is billed at 60, the rate on 19 Feb. `session_student.rate_charged` records 60; `rate_change.effective_from = 2025-02-15` matches the delivery date. |