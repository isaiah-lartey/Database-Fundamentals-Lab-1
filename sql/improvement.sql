-- One row per (session, student) with every fact an auditor would ask for:
-- who taught, who attended, what was billed, every reschedule, and every status change.
CREATE OR REPLACE VIEW v_session_audit AS
SELECT
    s.session_id,
    s.start_time,
    s.duration_min,
    s.status,
    s.capacity,
    t.name                                          AS tutor,
    sub.name                                        AS subject,
    st.name                                         AS student,
    ss.attendance,
    ss.rate_charged,
    ss.rate_change_id,
    rc.effective_from                               AS rate_effective_from,
    rc.changed_by                                   AS rate_set_by,
    rc.changed_at                                   AS rate_set_at,
    COALESCE(res.trail, '(never rescheduled)')      AS reschedule_trail,
    res.reschedule_count,
    COALESCE(chg.trail, '(no status change)')       AS status_change_trail,
    chg.last_status_change_at
FROM session s
JOIN tutor           t   ON t.tutor_id    = s.tutor_id
JOIN subject         sub ON sub.subject_id = s.subject_id
LEFT JOIN session_student ss ON ss.session_id = s.session_id
LEFT JOIN student         st ON st.student_id = ss.student_id
LEFT JOIN rate_change     rc ON rc.rate_change_id = ss.rate_change_id
LEFT JOIN LATERAL (
    SELECT COUNT(*) AS reschedule_count,
           STRING_AGG(
               TO_CHAR(r.from_start_time, 'YYYY-MM-DD HH24:MI') || ' -> ' ||
               TO_CHAR(r.to_start_time,   'YYYY-MM-DD HH24:MI') ||
               ' (' || r.changed_by || ', ' || TO_CHAR(r.changed_at, 'YYYY-MM-DD HH24:MI') || ')',
               ' | ' ORDER BY r.changed_at
           ) AS trail
    FROM session_reschedule r
    WHERE r.session_id = s.session_id
) res ON TRUE
LEFT JOIN LATERAL (
    SELECT COUNT(*) AS count,
           STRING_AGG(
               c.old_value || ' -> ' || c.new_value ||
               ' (' || c.changed_by || ', ' || TO_CHAR(c.changed_at, 'YYYY-MM-DD HH24:MI') || ')',
               ' | ' ORDER BY c.changed_at
           ) AS trail,
           MAX(c.changed_at) AS last_status_change_at
    FROM session_change c
    WHERE c.session_id = s.session_id
) chg ON TRUE
ORDER BY s.start_time, s.session_id, st.name;