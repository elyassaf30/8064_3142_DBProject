-- =====================================================================
-- Stage B - Constraints.sql
-- Three new constraints, added with ALTER TABLE, each with an INSERT that fails.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Constraint 1 - A gym membership is one of the plans:
-- 1 month, 3 months, half a year or a year (in days, allowing for month lengths).
-- ---------------------------------------------------------------------
ALTER TABLE GYM_MEMBERSHIP
ADD CONSTRAINT chk_gym_plan CHECK (
       (end_date - start_date) BETWEEN 28  AND 31
    OR (end_date - start_date) BETWEEN 87  AND 92
    OR (end_date - start_date) BETWEEN 178 AND 184
    OR (end_date - start_date) BETWEEN 362 AND 366);

-- Fails: a 2-month membership is not a plan
INSERT INTO GYM_MEMBERSHIP (membership_id, start_date, end_date, student_id)
VALUES (99999, DATE '2026-01-01', DATE '2026-03-01', 100001);

-- ---------------------------------------------------------------------
-- Constraint 2 - The room number starts with the floor number
-- (room 305 is on floor 3; floor 0 rooms are 1-99).
-- ---------------------------------------------------------------------
ALTER TABLE ROOM
ADD CONSTRAINT chk_room_number_floor CHECK (room_number / 100 = floor);

-- Fails: room 507 on floor 3
INSERT INTO ROOM (building_id, room_number, floor, capacity)
VALUES (411, 507, 3, 2);

-- ---------------------------------------------------------------------
-- Constraint 3 - A single tutoring session is at most 4 hours.
-- ---------------------------------------------------------------------
ALTER TABLE TUTORING_SESSION
ADD CONSTRAINT chk_tutoring_max_4_hours CHECK (hours <= 4);

-- Fails: a 4.5-hour session
INSERT INTO TUTORING_SESSION (session_id, course_name, session_date, hours, tutor_id, tutee_id)
VALUES (99999, 'Databases', DATE '2026-11-01', 4.5, 100001, 100002);
