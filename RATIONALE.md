
# Bright Path Tutoring Centre: Design Rationale

Cross-references: [`MODEL.md`](MODEL.md) (ERDs + ambiguity log), [`sql/schema.sql`](sql/schema.sql), [`sql/seed.sql`](sql/seed.sql), [`sql/queries.sql`](sql/queries.sql), [`sql/improvement.sql`](sql/improvement.sql), [`docs/refusal.txt`](docs/refusal.txt), [`docs/query-results.txt`](docs/query-results.txt), [`docs/improvement-result.txt`](docs/improvement-result.txt), Java layer in [`src/main/java/com/brightpath/`](src/main/java/com/brightpath/).

## Table of contents

1. [Modelling and normalisation](#1-modelling-and-normalisation)
2. [The double-booking rule](#2-the-double-booking-rule)
3. [History, audit, and the rate at time](#3-history-audit-and-the-rate-at-time)
4. [Group sessions without a rebuild](#4-group-sessions-without-a-rebuild)
5. [Free-form progress notes](#5-free-form-progress-notes)
6. [Defence in depth](#6-defence-in-depth)
7. [One improvement: `v_session_audit`](#7-one-improvement-v_session_audit)
8. [Known limits, stated rather than hidden](#8-known-limits-stated-rather-than-hidden)

---

## 1. Modelling and normalisation

Every fact is stored once, in one place, keyed by the entity it belongs to. The schema in [`sql/schema.sql`](sql/schema.sql) is in third normal form; every table has a dependency sentence in [MODEL.md Third normal form](MODEL.md#third-normal-form).

| Problem in the raw export | Fix in the schema |
|---|---|
| Abena's phone typed two ways (`0244111222`, `024 411 1222`) | `guardian` table with `UNIQUE (lower(email))` and `CHECK (email = lower(email))` |
| `tutors.csv.subjects = 'Maths; Science'` (list in a cell) | `tutor_subject` join table |
| Student repeats on every session row | `student` table; `session_student` links them |
| `rescheduled_from` on the same row as the new time | `session_reschedule` history table |
| Current rate overwrites past rate | `rate_change` history + `rate_charged` snapshot on `session_student` |
| Free-form notes mixed with session data | Separate `progress_note` table |

Ambiguity-by-ambiguity: [`MODEL.md Ambiguity log`](MODEL.md#ambiguity-log). The three highest-impact decisions are #1 (capacity), #2 (same slot), #3 (rate).

---

## 2. The double-booking rule

The brief says: **a tutor can never be booked for two students in the same slot, and the database itself must refuse it**. [`BUSINESS_QUESTIONS.md`](BUSINESS_QUESTIONS.md) makes that the must-never rule. A single "two students in one chair" failure mode exists at two levels, and both are enforced by the schema:

```mermaid
flowchart LR
    A[Two SESSIONS<br/>same tutor, same slot] -->|blocked by| U[UNIQUE<br/>one_booking_per_tutor_slot]
    A -->|blocked by| E[EXCLUDE<br/>no_tutor_overlap]
    B[One SESSION<br/>two STUDENTS] -->|blocked by| T[TRIGGER<br/>enforce_session_capacity]
    style U fill:#d4edda,stroke:#333
    style E fill:#d4edda,stroke:#333
    style T fill:#d4edda,stroke:#333
```

| Layer | Object in [`sql/schema.sql`](sql/schema.sql) | What it refuses |
|---|---|---|
| Partial UNIQUE | `one_booking_per_tutor_slot` on `(tutor_id, start_time)` WHERE status in SCHEDULED, COMPLETED | Second `session` at the same minute for the same tutor |
| Exclusion constraint | `no_tutor_overlap` using `gist` on `tutor_id` + `tsrange(start_time, start_time + duration_min)` | Overlapping ranges (15:00–16:30 vs 15:15–16:15) that UNIQUE alone would allow |
| Row-level trigger | `enforce_session_capacity` on `session_student` BEFORE INSERT, `FOR UPDATE` on `session` | Second student on a session whose `capacity = 1` |

Three decisions worth defending:

- **Why both UNIQUE and EXCLUDE?** EXCLUDE already rejects exact duplicates (identical ranges overlap). The UNIQUE index is redundant but kept: it produces a clearer error message, has no `btree_gist` dependency, and is a cheap backstop if the exclusion is ever dropped. See section 6.
- **Why a trigger for capacity?** `session.capacity` cannot be expressed as a CHECK across two tables. The trigger counts rows in `session_student`, locks the parent `session` row so two concurrent inserts cannot both pass, and raises `check_violation` when `enrolled >= capacity`. Ambiguity [MODEL.md #1](MODEL.md#ambiguity-log).
- **Why `capacity = 1` by default?** One-to-one is the current business. Group sessions arrive at higher capacities without changing the rule. Ambiguity [MODEL.md #1](MODEL.md#ambiguity-log).

Proof that all three refusals fire: [`docs/refusal.txt`](docs/refusal.txt) Tests 1, 2, 7, 8. To see them live: `INSERT` a second session for `Mr Adjei` at `2025-02-25 13:00` and a second student on `session_id = 1`.

---

## 3. History, audit, and the rate at time

The brief: *"when a rate or a session is changed, he wants to know who changed it and when"*. Three tables carry that history:

```mermaid
erDiagram
    session ||--o{ session_reschedule : "time moves"
    session ||--o{ session_change : "other field changes"
    student ||--o{ rate_change : "rate history"
    session_student }o--|| rate_change : "provenance"
    session_student {
        numeric rate_charged "frozen snapshot"
        int rate_change_id FK
    }
```

| Change | Table | Why separate |
|---|---|---|
| Session moved (start_time) | `session_reschedule` (from, to, reason, who, when) | Has business shape a generic log cannot hold; feeds Q4 |
| Session status changed (or other field) | `session_change` — written by trigger `log_session_change` on `session` | One row per change, `field_changed <> 'start_time'` |
| Student rate changed | `rate_change` (old, new, effective_from, who, when) | Full history; query the rate on a date = latest row where `effective_from <= date` |

The rate on a session is stored two ways, on `session_student`:

- **`rate_change_id`** — foreign key to the row that was live. Composite key `(student_id, rate_change_id)` → `rate_change(student_id, rate_change_id)` so the rate can only belong to the same student (gap that other schemas miss).
- **`rate_charged`** — a frozen `numeric` snapshot. **In a dispute, this number wins.** A retroactive correction to `rate_change` must never rewrite a past bill. Ambiguity [MODEL.md #3](MODEL.md#ambiguity-log).

`rate_change.old_rate` is derivable (previous row's `new_rate`). Kept as a **deliberate snapshot** — at write time it records what the manager saw. That is the same argument as `rate_charged`; section 8 lists the trade-off.

Worked through Q4 / Q5: see [`docs/query-results.txt`](docs/query-results.txt).

---

## 4. Group sessions without a rebuild

The brief: *"the centre is about to add group sessions, one tutor teaches several students at once, alongside one-to-one"*.

The schema already absorbs it. Nothing in `session` names a student. Students attach through `session_student`, one row per (session, student):

```
one-to-one session: session_id = 5, capacity = 1
                    session_student: (5, 3)                ← one row
group session:      session_id = 7, capacity = 6
                    session_student: (7, 3), (7, 4), (7, 5) ← many rows
```

Same model, same queries, same constraints. Q1's `EXISTS (… attendance = 'ATTENDED')` already means *"at least one student attended"*, which is still correct for a group. Ambiguity [MODEL.md #16](MODEL.md#ambiguity-log).

---

## 5. Free-form progress notes

Decision: **relational table, `TEXT` body, one optional note per (session, student)** — `progress_note` in [`sql/schema.sql`](sql/schema.sql). Ambiguity [MODEL.md #11](MODEL.md#ambiguity-log).

Reasoning:

- Postgres `TEXT` has no practical length limit (`VARCHAR(n)` does; `TEXT` stores out-of-line via TOAST). *"Cells follow limits"* is a MySQL habit, not a Postgres one.
- Notes need the same joins as everything else — *"all of Abena's notes in chronological order"* is a one-line `WHERE student_id = ? ORDER BY written_at`.
- The composite FK `progress_note(session_id, student_id) → session_student` prevents a note for a student who was never in the session.
- A document store adds a second system to operate and breaks joins to the relational data, for no benefit at this scale. Revisit only if notes become structured or huge.

**Cost of keeping them in Postgres:** no full-text search out of the box — `LIKE '%term%'` scans every row. Adding a `tsvector` index restores search; a `jsonb` column with `jsonb_path_ops` is the middle path if notes later grow structure. Neither is worth it at this scale.

---

## 6. Defence in depth

The rule is enforced **at three levels**, not one. The database is the level that cannot be bypassed by application code.

| Level | Where | What it catches |
|---|---|---|
| Application input validation | (out of scope, would sit in the UI/controller) | Bad dates, missing fields — for UX |
| DAO layer | [`src/main/java/com/brightpath/dao/`](src/main/java/com/brightpath/dao/) | Parameterises every value; the shape of the query cannot be changed by input |
| Database constraints | [`sql/schema.sql`](sql/schema.sql) | The rule itself: UNIQUE, EXCLUDE, triggers, CHECKs, FKs, RESTRICT |

Why keep the **partial UNIQUE beside the EXCLUDE**:

- **Clearer error** — `duplicate key value` vs the EXCLUDE's `conflicting key value` with the tsrange DETAIL (see [`docs/refusal.txt`](docs/refusal.txt) Tests 1 and 2).
- **No `btree_gist` dependency** — the UNIQUE works on any Postgres even without the extension.
- **Cheap backstop** — an index on `(tutor_id, start_time)` is small; if the exclusion ever misbehaves, the UNIQUE still refuses the common case.

None of this replaces the app-layer check; the point is that the app-layer check is *additional*, not the enforcement.

---

## 7. One improvement: `v_session_audit`

[`sql/improvement.sql`](sql/improvement.sql) — a view that returns **one row per session-student**, pre-joined with:

- the session, tutor, subject, capacity, status;
- the student, attendance, `rate_charged`, and the `rate_change` row it came from (effective_from, changed_by, changed_at);
- `reschedule_trail` — every from→to, with who and when, as one string;
- `reschedule_count`;
- `status_change_trail` — every status change, with who and when;
- `last_status_change_at`.

Run result: [`docs/improvement-result.txt`](docs/improvement-result.txt) — session 38 for Abena Osei shows both reschedule rows, `reschedule_count = 2`, rate 60 effective 2025-02-15 set by Centre manager.

**Why an auditor cares** (three sentences): a disputed bill requires the whole trail in one place — who taught, who attended, what rate was charged and its source, every move of the session, every status change. Chasing that across six tables invites missed joins and silent gaps. One read-only view makes the trail a single `SELECT`, and because it is a view over the live tables it can never drift from the source of truth.

**Why this, not an index:** indexes speed up reads, but auditors need the *shape* of the data, not the speed. A view is the reportable artifact; an index is a plumbing choice.

---

## 8. Known limits, stated rather than hidden

Documented here, not fixed, because each is out of the brief's scope.

| Limit | Where | Why logged, not fixed |
|---|---|---|
| `changed_by` records `current_user` (the DB role, e.g. `postgres`), not the staff member | `session_change`, `session_reschedule`, `rate_change` | No staff table exists in the brief. Real attribution needs a staff table + `SET LOCAL app.staff_id` per transaction. Live-review answer: *"I know it says postgres; the fix is a staff table, which I chose not to add scope for."* |
| `session_student` changes (attendance, `rate_charged`) are not audited | `session_student` | The frozen snapshot answers the billing question from the row itself; a full edit history is out of scope. |
| Direct `UPDATE` on `session.start_time` bypasses `session_reschedule` | Application-level (no trigger) | Trigger would need to know it is *not* a reschedule; too easy to get wrong. The app writes both in one transaction (see the note under Referential actions in [`MODEL.md`](MODEL.md#referential-actions)). |
| `session.tutor_id` / `subject_id` changes not audited by trigger | `session_change` (only fires on status) | Status changes are what a disputed bill turns on. Broader audit is stretch. |
| `session_student.rate_change_id` was not guarded to the same student | `session_student` FK | - **Fixed** — composite FK `(student_id, rate_change_id) → rate_change(student_id, rate_change_id)`.|
| `rate_change.old_rate` is derivable | `rate_change` | Kept as a deliberate snapshot — the value the manager saw at write time. If a previous row is later corrected, `old_rate` stays as the audit record. |
| No show billing | Queries Q1/Q2 (filter `attendance = 'ATTENDED'`) | No-shows stored but neither delivered nor billed, matching the raw export where `NO_SHOW` was its own status. Billing it is one clause in Q2 (`attendance IN ('ATTENDED','NO_SHOW')`). Ambiguity [MODEL.md #10](MODEL.md#ambiguity-log). |
| `tutor_subject` records the roster but is not enforced on `session` | `session.subject_id` is free | 18 of 41 historical sessions contradict `tutors.csv`. A constraint would reject real history. Ambiguity [MODEL.md #13](MODEL.md#ambiguity-log). |
| No staff/user table; no login | Everywhere | Out of scope for the brief. |

