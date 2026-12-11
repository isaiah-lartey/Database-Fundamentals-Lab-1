-- Bright Path seed data, derived from data/*.csv. Run after schema.sql.
-- Plain INSERTs only: nothing here depends on any raw_* table.
-- Decisions (see MODEL.md): sessions 36/37/38 are one lesson (kept as 38, with two reschedules);
-- session 40 (Kojo, Mr Adjei, 2025-02-25 13:00) is NOT seeded because it double-books session 39;
-- every student gets an initial rate row dated 2025-02-01; guardian emails are lowercased.

BEGIN;

INSERT INTO tutor (name) VALUES
  ('Mr Adjei'),
  ('Ms Bonsu'),
  ('Mr Tetteh'),
  ('Ms Owusu');

INSERT INTO subject (name) VALUES
  ('English'),
  ('French'),
  ('Maths'),
  ('Science');

INSERT INTO tutor_subject (tutor_id, subject_id)
SELECT t.tutor_id, s.subject_id FROM (VALUES
  ('Mr Adjei','Maths'),
  ('Mr Adjei','Science'),
  ('Ms Bonsu','English'),
  ('Ms Bonsu','French'),
  ('Mr Tetteh','Science'),
  ('Mr Tetteh','Maths'),
  ('Ms Owusu','French'),
  ('Ms Owusu','English')
) v(tutor, subject)
JOIN tutor t ON t.name = v.tutor JOIN subject s ON s.name = v.subject;

INSERT INTO student (name) VALUES
  ('Selorm Agbeko'),
  ('Esi Quaye'),
  ('Kojo Mensah'),
  ('Abena Osei'),
  ('Maimuna Iddrisu'),
  ('Adwoa Frimpong'),
  ('Fiifi Tetteh');

INSERT INTO guardian (name, phone, email) VALUES
  ('Mr Agbeko','0277770006','agbeko.g@example.com'),
  ('Mrs Quaye','0244880007','quaye.g@example.com'),
  ('Mr Mensah','0201110002','mensah.g@example.com'),
  ('Mrs Osei','0209990003','osei.g@example.com'),
  ('Mrs Iddrisu','0246660005','iddrisu.g@example.com'),
  ('Mrs Frimpong','0244555001','frimpong.g@example.com'),
  ('Mr Tetteh','0559990004','tetteh.g@example.com');

INSERT INTO guardian_student (guardian_id, student_id)
SELECT g.guardian_id, s.student_id FROM (VALUES
  ('agbeko.g@example.com','Selorm Agbeko'),
  ('quaye.g@example.com','Esi Quaye'),
  ('mensah.g@example.com','Kojo Mensah'),
  ('osei.g@example.com','Abena Osei'),
  ('iddrisu.g@example.com','Maimuna Iddrisu'),
  ('frimpong.g@example.com','Adwoa Frimpong'),
  ('tetteh.g@example.com','Fiifi Tetteh')
) v(email, student)
JOIN guardian g ON g.email = v.email JOIN student s ON s.name = v.student;

INSERT INTO rate_change (student_id, old_rate, new_rate, effective_from, changed_by, changed_at)
SELECT s.student_id, v.old_rate, v.new_rate, v.effective_from::date, v.changed_by, v.changed_at::timestamptz FROM (VALUES
  ('Selorm Agbeko',NULL::numeric,80::numeric,'2025-02-01','Data migration','2025-02-01 09:00'),
  ('Esi Quaye',NULL::numeric,60::numeric,'2025-02-01','Data migration','2025-02-01 09:00'),
  ('Kojo Mensah',NULL::numeric,60::numeric,'2025-02-01','Data migration','2025-02-01 09:00'),
  ('Kojo Mensah',60::numeric,70::numeric,'2025-02-15','Centre manager','2025-02-15 09:00'),
  ('Abena Osei',NULL::numeric,50::numeric,'2025-02-01','Data migration','2025-02-01 09:00'),
  ('Abena Osei',50::numeric,60::numeric,'2025-02-15','Centre manager','2025-02-15 09:00'),
  ('Maimuna Iddrisu',NULL::numeric,60::numeric,'2025-02-01','Data migration','2025-02-01 09:00'),
  ('Adwoa Frimpong',NULL::numeric,80::numeric,'2025-02-01','Data migration','2025-02-01 09:00'),
  ('Fiifi Tetteh',NULL::numeric,60::numeric,'2025-02-01','Data migration','2025-02-01 09:00')
) v(student, old_rate, new_rate, effective_from, changed_by, changed_at)
JOIN student s ON s.name = v.student;

INSERT INTO session (session_id, tutor_id, subject_id, start_time, duration_min, status)
OVERRIDING SYSTEM VALUE
SELECT v.id, t.tutor_id, s.subject_id, v.start_time::timestamp, v.duration, v.status FROM (VALUES
  (1,'Mr Adjei','Science','2025-02-03 16:00',60,'COMPLETED'),
  (2,'Mr Tetteh','English','2025-02-04 15:00',60,'COMPLETED'),
  (3,'Mr Adjei','Science','2025-02-04 16:00',60,'COMPLETED'),
  (4,'Mr Tetteh','English','2025-02-04 17:00',60,'COMPLETED'),
  (5,'Ms Bonsu','Science','2025-02-05 15:00',60,'COMPLETED'),
  (6,'Ms Bonsu','English','2025-02-05 16:00',60,'COMPLETED'),
  (7,'Ms Bonsu','French','2025-02-05 17:00',60,'COMPLETED'),
  (8,'Mr Adjei','English','2025-02-06 16:00',60,'COMPLETED'),
  (9,'Ms Bonsu','French','2025-02-06 17:00',60,'COMPLETED'),
  (10,'Mr Adjei','Science','2025-02-07 16:00',60,'COMPLETED'),
  (11,'Mr Adjei','Maths','2025-02-07 17:00',60,'COMPLETED'),
  (12,'Mr Tetteh','English','2025-02-10 15:00',60,'COMPLETED'),
  (13,'Mr Tetteh','French','2025-02-11 15:00',60,'COMPLETED'),
  (14,'Mr Tetteh','English','2025-02-11 16:00',60,'COMPLETED'),
  (15,'Mr Tetteh','French','2025-02-11 17:00',60,'CANCELLED'),
  (16,'Mr Tetteh','French','2025-02-12 15:00',60,'COMPLETED'),
  (17,'Ms Bonsu','Science','2025-02-12 16:00',60,'COMPLETED'),
  (18,'Mr Tetteh','Science','2025-02-12 17:00',60,'COMPLETED'),
  (19,'Mr Adjei','French','2025-02-14 15:00',60,'COMPLETED'),
  (20,'Mr Tetteh','Science','2025-02-17 16:00',60,'COMPLETED'),
  (21,'Ms Bonsu','English','2025-02-18 17:00',60,'COMPLETED'),
  (22,'Mr Tetteh','English','2025-02-19 15:00',60,'COMPLETED'),
  (23,'Mr Adjei','French','2025-02-19 17:00',60,'COMPLETED'),
  (24,'Mr Adjei','Maths','2025-02-20 15:00',60,'COMPLETED'),
  (25,'Ms Bonsu','Science','2025-02-20 16:00',60,'COMPLETED'),
  (26,'Mr Adjei','English','2025-02-21 16:00',60,'COMPLETED'),
  (27,'Mr Adjei','Science','2025-02-24 15:00',60,'COMPLETED'),
  (28,'Mr Adjei','English','2025-02-24 17:00',60,'COMPLETED'),
  (29,'Mr Adjei','English','2025-02-25 16:00',60,'COMPLETED'),
  (30,'Mr Tetteh','Maths','2025-02-26 16:00',60,'COMPLETED'),
  (31,'Mr Tetteh','Maths','2025-02-27 15:00',60,'COMPLETED'),
  (32,'Mr Adjei','French','2025-02-27 17:00',60,'COMPLETED'),
  (33,'Ms Bonsu','English','2025-02-04 14:00',60,'COMPLETED'),
  (34,'Ms Bonsu','English','2025-02-11 14:00',60,'CANCELLED'),
  (35,'Ms Bonsu','English','2025-02-18 14:00',60,'COMPLETED'),
  (38,'Mr Tetteh','Science','2025-02-19 18:00',60,'COMPLETED'),
  (39,'Mr Adjei','Maths','2025-02-25 13:00',60,'COMPLETED'),
  (41,'Ms Bonsu','French','2025-02-26 14:00',60,'COMPLETED')
) v(id, tutor, subject, start_time, duration, status)
JOIN tutor t ON t.name = v.tutor JOIN subject s ON s.name = v.subject;
SELECT setval(pg_get_serial_sequence('session', 'session_id'), (SELECT max(session_id) FROM session));

INSERT INTO session_student (session_id, student_id, attendance, rate_change_id, rate_charged)
SELECT v.session_id, s.student_id, v.attendance, rc.rate_change_id, v.rate
FROM (VALUES
  (1,'Selorm Agbeko','ATTENDED','2025-02-01',80),
  (2,'Esi Quaye','ATTENDED','2025-02-01',60),
  (3,'Kojo Mensah','ATTENDED','2025-02-01',60),
  (4,'Selorm Agbeko','ATTENDED','2025-02-01',80),
  (5,'Selorm Agbeko','ATTENDED','2025-02-01',80),
  (6,'Abena Osei','ATTENDED','2025-02-01',50),
  (7,'Maimuna Iddrisu','ATTENDED','2025-02-01',60),
  (8,'Esi Quaye','ATTENDED','2025-02-01',60),
  (9,'Kojo Mensah','ATTENDED','2025-02-01',60),
  (10,'Adwoa Frimpong','ATTENDED','2025-02-01',80),
  (11,'Esi Quaye','ATTENDED','2025-02-01',60),
  (12,'Abena Osei','ATTENDED','2025-02-01',50),
  (13,'Fiifi Tetteh','ATTENDED','2025-02-01',60),
  (14,'Abena Osei','ATTENDED','2025-02-01',50),
  (15,'Selorm Agbeko','CANCELLED','2025-02-01',80),
  (16,'Selorm Agbeko','ATTENDED','2025-02-01',80),
  (17,'Adwoa Frimpong','ATTENDED','2025-02-01',80),
  (18,'Fiifi Tetteh','ATTENDED','2025-02-01',60),
  (19,'Esi Quaye','ATTENDED','2025-02-01',60),
  (20,'Maimuna Iddrisu','ATTENDED','2025-02-01',60),
  (21,'Selorm Agbeko','ATTENDED','2025-02-01',80),
  (22,'Abena Osei','ATTENDED','2025-02-15',60),
  (23,'Abena Osei','NO_SHOW','2025-02-15',60),
  (24,'Kojo Mensah','ATTENDED','2025-02-15',70),
  (25,'Kojo Mensah','NO_SHOW','2025-02-15',70),
  (26,'Fiifi Tetteh','ATTENDED','2025-02-01',60),
  (27,'Abena Osei','ATTENDED','2025-02-15',60),
  (28,'Adwoa Frimpong','ATTENDED','2025-02-01',80),
  (29,'Kojo Mensah','ATTENDED','2025-02-15',70),
  (30,'Maimuna Iddrisu','ATTENDED','2025-02-01',60),
  (31,'Kojo Mensah','ATTENDED','2025-02-15',70),
  (32,'Abena Osei','ATTENDED','2025-02-15',60),
  (33,'Selorm Agbeko','NO_SHOW','2025-02-01',80),
  (34,'Selorm Agbeko','CANCELLED','2025-02-01',80),
  (35,'Selorm Agbeko','NO_SHOW','2025-02-01',80),
  (38,'Abena Osei','ATTENDED','2025-02-15',60),
  (39,'Adwoa Frimpong','ATTENDED','2025-02-01',80),
  (41,'Fiifi Tetteh','ATTENDED','2025-02-01',60)
) v(session_id, student, attendance, eff, rate)
JOIN student s ON s.name = v.student
JOIN rate_change rc ON rc.student_id = s.student_id AND rc.effective_from = v.eff::date;

-- Abena's Science lesson: 12 Feb 18:00 -> 13 Feb 18:00 -> 19 Feb 18:00 (the CSV spread it over rows 36, 37, 38).
-- The CSV does not say who moved it or why, so changed_by records that.
INSERT INTO session_reschedule (session_id, from_start_time, to_start_time, changed_by, changed_at) VALUES
  (38, '2025-02-12 18:00', '2025-02-13 18:00', 'Unknown (from CSV export)', '2025-02-12 18:00'),
  (38, '2025-02-13 18:00', '2025-02-19 18:00', 'Unknown (from CSV export)', '2025-02-13 18:00');

INSERT INTO progress_note (session_id, student_id, author, written_at, body)
SELECT v.session_id, s.student_id, v.author, v.start_time::timestamp + interval '1 hour', v.body
FROM (VALUES
  (2,'Esi Quaye','Mr Tetteh','2025-02-04 15:00','Fractions now solid; start decimals next week.'),
  (4,'Selorm Agbeko','Mr Tetteh','2025-02-04 17:00','Fractions now solid; start decimals next week.'),
  (5,'Selorm Agbeko','Ms Bonsu','2025-02-05 15:00','Struggled with essay structure.'),
  (6,'Abena Osei','Ms Bonsu','2025-02-05 16:00','Struggled with essay structure.'),
  (7,'Maimuna Iddrisu','Ms Bonsu','2025-02-05 17:00','Struggled with essay structure.'),
  (8,'Esi Quaye','Mr Adjei','2025-02-06 16:00','Struggled with essay structure.'),
  (9,'Kojo Mensah','Ms Bonsu','2025-02-06 17:00','Needs more practice reading aloud.'),
  (12,'Abena Osei','Mr Tetteh','2025-02-10 15:00','Needs more practice reading aloud.'),
  (13,'Fiifi Tetteh','Mr Tetteh','2025-02-11 15:00','Needs more practice reading aloud.'),
  (14,'Abena Osei','Mr Tetteh','2025-02-11 16:00','Struggled with essay structure.'),
  (16,'Selorm Agbeko','Mr Tetteh','2025-02-12 15:00','Excellent progress, ahead of the class.'),
  (17,'Adwoa Frimpong','Ms Bonsu','2025-02-12 16:00','Fractions now solid; start decimals next week.'),
  (18,'Fiifi Tetteh','Mr Tetteh','2025-02-12 17:00','Fractions now solid; start decimals next week.'),
  (19,'Esi Quaye','Mr Adjei','2025-02-14 15:00','Struggled with essay structure.'),
  (20,'Maimuna Iddrisu','Mr Tetteh','2025-02-17 16:00','Needs more practice reading aloud.'),
  (24,'Kojo Mensah','Mr Adjei','2025-02-20 15:00','Excellent progress, ahead of the class.'),
  (27,'Abena Osei','Mr Adjei','2025-02-24 15:00','Excellent progress, ahead of the class.'),
  (28,'Adwoa Frimpong','Mr Adjei','2025-02-24 17:00','Struggled with essay structure.'),
  (29,'Kojo Mensah','Mr Adjei','2025-02-25 16:00','Needs more practice reading aloud.'),
  (32,'Abena Osei','Mr Adjei','2025-02-27 17:00','Excellent progress, ahead of the class.')
) v(session_id, student, author, start_time, body)
JOIN student s ON s.name = v.student;

COMMIT;