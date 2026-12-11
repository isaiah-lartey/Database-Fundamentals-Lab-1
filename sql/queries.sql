-- Bright Path Tutoring Centre: answers to BUSINESS_QUESTIONS.md. Run after schema.sql and seed.sql.
-- "Today" is 2025-02-28, so "last month" is February 2025: start_time >= '2025-02-01' AND < '2025-03-01'.
-- Half-open range, so a session at 23:30 on 28 Feb is still counted and nothing in March is.
-- "Completed" follows the source export, where NO_SHOW was its own status: the session is COMPLETED
-- and the student ATTENDED. A no-show is stored (attendance = 'NO_SHOW') but not counted as delivered.

-- Q1. Completed sessions per tutor in February, including tutors with none.
-- LEFT JOIN keeps every tutor; the February and COMPLETED filters sit in ON, because in WHERE they
-- would drop tutors with no sessions (Ms Owusu) and turn the outer join back into an inner join.
SELECT t.name                  AS tutor,
       COUNT(s.session_id)     AS sessions_delivered
FROM tutor t
LEFT JOIN session s
       ON s.tutor_id   = t.tutor_id
      AND s.status     = 'COMPLETED'
      AND s.start_time >= DATE '2025-02-01'
      AND s.start_time <  DATE '2025-03-01'
      AND EXISTS (SELECT 1 FROM session_student ss          -- delivered = at least one student attended
                  WHERE ss.session_id = s.session_id         -- (still right once group sessions arrive)
                    AND ss.attendance = 'ATTENDED')
GROUP BY t.tutor_id, t.name
ORDER BY sessions_delivered DESC, t.name;

-- Q2. Revenue by subject for completed February sessions, at the rate in force on each session's date.
-- rate_charged is the snapshot taken from rate_change on the session date; billed per hour, so x duration/60.
SELECT sub.name                                                        AS subject,
       COUNT(ss.session_id)                                            AS attended_sessions,
       COALESCE(SUM(ss.rate_charged * s.duration_min / 60.0), 0)::NUMERIC(10,2) AS revenue_ghs
FROM subject sub
LEFT JOIN (session s
           JOIN session_student ss
             ON ss.session_id = s.session_id
            AND ss.attendance = 'ATTENDED')   -- policy: no-shows not billed; add 'NO_SHOW' here to bill them
       ON s.subject_id  = sub.subject_id
      AND s.status      = 'COMPLETED'
      AND s.start_time >= DATE '2025-02-01'
      AND s.start_time <  DATE '2025-03-01'
GROUP BY sub.subject_id, sub.name
ORDER BY revenue_ghs DESC, sub.name;

-- Q2 check. Every snapshot matches the rate history on its session date: expect 0 rows.
SELECT ss.session_id, st.name AS student, ss.rate_charged, rc.new_rate AS rate_on_the_day
FROM session_student ss
JOIN session s  ON s.session_id  = ss.session_id
JOIN student st ON st.student_id = ss.student_id
JOIN LATERAL (SELECT r.new_rate
              FROM rate_change r
              WHERE r.student_id = ss.student_id
                AND r.effective_from <= s.start_time::date
              ORDER BY r.effective_from DESC
              LIMIT 1) rc ON TRUE
WHERE rc.new_rate <> ss.rate_charged;

-- Q3. Students with two or more February sessions that were cancelled or missed (no-show).
-- GROUP BY the student, then HAVING keeps only those with 2+ misses.
SELECT st.name                                                         AS student,
       COUNT(*) FILTER (WHERE s.status = 'CANCELLED'
                           OR ss.attendance = 'CANCELLED')             AS cancelled,
       COUNT(*) FILTER (WHERE ss.attendance = 'NO_SHOW')               AS no_shows,
       COUNT(*)                                                        AS total_missed
FROM student st
JOIN session_student ss ON ss.student_id = st.student_id
JOIN session s          ON s.session_id  = ss.session_id
WHERE s.start_time >= DATE '2025-02-01'
  AND s.start_time <  DATE '2025-03-01'
  AND (s.status = 'CANCELLED' OR ss.attendance IN ('CANCELLED', 'NO_SHOW'))
GROUP BY st.student_id, st.name
HAVING COUNT(*) >= 2
ORDER BY total_missed DESC, st.name;

-- Q4. Full history of Abena Osei's Science session that finally took place on 2025-02-19:
-- one row per reschedule (oldest first), with the rate she was charged and the rate_change it came from.
-- LEFT JOIN so a session that was never moved still returns one row with its rate.
SELECT s.session_id,
       st.name                    AS student,
       t.name                     AS tutor,
       sub.name                   AS subject,
       sr.from_start_time         AS moved_from,
       sr.to_start_time           AS moved_to,
       sr.reason,
       sr.changed_by,
       sr.changed_at,
       s.start_time               AS final_start_time,
       s.status,
       ss.attendance,
       ss.rate_charged            AS rate_charged_ghs,
       rc.effective_from          AS rate_effective_from,
       rc.changed_by              AS rate_set_by
FROM session s
JOIN session_student ss      ON ss.session_id   = s.session_id
JOIN student st              ON st.student_id   = ss.student_id
JOIN tutor t                 ON t.tutor_id      = s.tutor_id
JOIN subject sub             ON sub.subject_id  = s.subject_id
JOIN rate_change rc          ON rc.rate_change_id = ss.rate_change_id
LEFT JOIN session_reschedule sr ON sr.session_id = s.session_id
WHERE st.name  = 'Abena Osei'
  AND sub.name = 'Science'
  AND s.start_time >= DATE '2025-02-19'
  AND s.start_time <  DATE '2025-02-20'
ORDER BY sr.changed_at, sr.session_reschedule_id;

-- Q5. A student's rate on a given date (Kojo Mensah on 2025-02-10):
-- the latest rate_change that took effect on or before that date.
SELECT st.name          AS student,
       DATE '2025-02-10' AS on_date,
       rc.new_rate      AS rate_ghs,
       rc.effective_from,
       rc.changed_by
FROM student st
JOIN rate_change rc ON rc.student_id = st.student_id
WHERE st.name = 'Kojo Mensah'
  AND rc.effective_from <= DATE '2025-02-10'
ORDER BY rc.effective_from DESC
LIMIT 1;