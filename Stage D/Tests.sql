-- =====================================================================
--  Stage D - Tests.sql
--  Runs every program on its own and shows that it works:
--  the result, the change in the database, and every exception.
--  Run after the two main programs. Statements that are expected to fail
--  are marked "-- expected: exception"; run the file in psql (or one
--  statement at a time in pgAdmin), so a failing statement does not stop the rest.
-- =====================================================================


-- =====================================================================
-- Function 1: fn_training_gap_report (ref cursor)
-- =====================================================================

-- Department 107 (Finance & Accounting): open the cursor and read it
BEGIN;
SELECT fn_training_gap_report(107, 2);
FETCH ALL FROM training_gap_cursor;
COMMIT;

-- expected: exception - unknown department
SELECT fn_training_gap_report(9999, 2);

-- expected: exception - years must be positive
SELECT fn_training_gap_report(107, 0);


-- =====================================================================
-- Function 2: fn_manager_bonus_pct
-- =====================================================================

-- Raise earned by a few dorm managers (occupancy on 2025-12-01)
SELECT d.staff_id,
       s.first_name || ' ' || s.last_name             AS manager,
       fn_manager_bonus_pct(d.staff_id, DATE '2025-12-01') AS raise_pct
FROM dorm_manager d
JOIN staff_member s ON s.staff_id = d.staff_id
WHERE d.staff_id IN (3, 4, 1, 38)
ORDER BY raise_pct DESC, d.staff_id;

-- expected: exception - staff member 2001 is an administrative employee
SELECT fn_manager_bonus_pct(2001, DATE '2025-12-01');


-- =====================================================================
-- Procedure 1: pr_assign_training
-- =====================================================================

-- Before: records of course 201 on 2023-03-15 for department 107
SELECT COUNT(*) AS rows_before
FROM employee_training t
JOIN staff_member s ON s.staff_id = t.staff_id
WHERE s.department_id = 107 AND t.course_id = 201 AND t.completion_date = DATE '2023-03-15';

-- Register an old session (2023-03-15) for the employees of department 107 who need training
CALL pr_assign_training(107, 201, DATE '2023-03-15');

-- After: the new rows
SELECT t.staff_id, s.first_name || ' ' || s.last_name AS employee, t.course_id, t.completion_date
FROM employee_training t
JOIN staff_member s ON s.staff_id = t.staff_id
WHERE s.department_id = 107 AND t.course_id = 201 AND t.completion_date = DATE '2023-03-15';

-- The same call again: the rows already exist, unique_violation is caught and counted
CALL pr_assign_training(107, 201, DATE '2023-03-15');

-- expected: exception - unknown course
CALL pr_assign_training(107, 9999);

-- expected: exception - course date in the future
CALL pr_assign_training(107, 201, CURRENT_DATE + 1);


-- =====================================================================
-- Procedure 2: pr_dorm_manager_raises
-- =====================================================================

-- The raises were given by main program 2. Running again the same year:
-- every manager who got a raise is skipped
CALL pr_dorm_manager_raises(DATE '2025-12-01');

-- The database after the raises: salary, raise date, and the history row
SELECT s.staff_id, s.base_salary, s.last_raise_date,
       h.old_salary, h.new_salary, h.reason
FROM staff_member s
JOIN salary_history h ON h.staff_id = s.staff_id
WHERE s.staff_id IN (1, 4, 38)
ORDER BY s.staff_id;

-- expected: exception - date in the future
CALL pr_dorm_manager_raises(CURRENT_DATE + 7);


-- =====================================================================
-- Trigger 1: trg_salary_change (BEFORE UPDATE OF base_salary)
-- =====================================================================

SELECT staff_id, base_salary, last_raise_date FROM staff_member WHERE staff_id = 2001;

-- expected: exception - salary cannot go down
UPDATE staff_member SET base_salary = base_salary - 100 WHERE staff_id = 2001;

-- expected: exception - raise above 20%
UPDATE staff_member SET base_salary = ROUND(base_salary * 1.25, 2) WHERE staff_id = 2001;

-- allowed: a 4% raise, written to salary_history as a manual update
UPDATE staff_member SET base_salary = ROUND(base_salary * 1.04, 2) WHERE staff_id = 2001;

SELECT staff_id, base_salary, last_raise_date FROM staff_member WHERE staff_id = 2001;
SELECT * FROM salary_history WHERE staff_id = 2001;


-- =====================================================================
-- Trigger 2: trg_room_capacity (BEFORE INSERT OR UPDATE on ASSIGNED_TO)
-- Building 2: room 2 has 1 bed, already taken in 2025/26.
--             room 201 has 3 beds, 1 taken.
-- Student 100003 has no dorm assignment in 2025/26.
-- =====================================================================

-- expected: exception - room 2 is full
INSERT INTO assigned_to (student_id, building_id, room_number, start_date, end_date, monthly_rent)
VALUES (100003, 2, 2, DATE '2025-10-01', DATE '2026-07-31', 2200);

-- allowed: room 201 has free beds
INSERT INTO assigned_to (student_id, building_id, room_number, start_date, end_date, monthly_rent)
VALUES (100003, 2, 201, DATE '2025-10-01', DATE '2026-07-31', 2200);

SELECT * FROM assigned_to
WHERE student_id = 100003 AND start_date = DATE '2025-10-01';

-- expected: exception - moving the student to room 202 (1 bed, taken)
UPDATE assigned_to
SET room_number = 202
WHERE student_id = 100003 AND building_id = 2 AND room_number = 201
  AND start_date = DATE '2025-10-01';
