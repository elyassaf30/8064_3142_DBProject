-- =====================================================================
--  Stage C - Views.sql
--  Two views on the integrated database, one for each original unit,
--  and two queries on each view.
-- =====================================================================


-- =====================================================================
-- VIEW 1 - Student Welfare unit: v_student_housing
-- One row for every dorm assignment: the student, the room, the building,
-- the rent and the dorm manager in charge of the building.
-- Joins 5 tables: STUDENT, ASSIGNED_TO, ROOM, BUILDING, STAFF_MEMBER.
-- =====================================================================

CREATE OR REPLACE VIEW v_student_housing AS
SELECT a.student_id,
       st.first_name || ' ' || st.last_name   AS student_name,
       st.phone                               AS student_phone,
       b.building_id,
       b.building_name,
       b.campus,
       a.room_number,
       r.floor,
       r.capacity                             AS room_capacity,
       a.start_date,
       a.end_date,
       a.monthly_rent,
       b.manager_id,
       m.first_name || ' ' || m.last_name     AS manager_name,
       m.phone                                AS manager_phone
FROM ASSIGNED_TO  a
JOIN STUDENT      st ON st.student_id = a.student_id
JOIN ROOM         r  ON r.building_id = a.building_id
                    AND r.room_number = a.room_number
JOIN BUILDING     b  ON b.building_id = a.building_id
JOIN STAFF_MEMBER m  ON m.staff_id    = b.manager_id;

-- Sample of the view
SELECT * FROM v_student_housing
ORDER BY student_id, start_date
LIMIT 10;

-- ---------------------------------------------------------------------
-- Query 1.1 - Rent and occupancy by campus on the reference date (2025-12-01)
-- How many students live on each campus, and what they pay.
-- ---------------------------------------------------------------------
SELECT campus,
       COUNT(*)                          AS residents,
       COUNT(DISTINCT building_id)       AS buildings_in_use,
       ROUND(AVG(monthly_rent), 2)       AS avg_rent,
       MIN(monthly_rent)                 AS min_rent,
       MAX(monthly_rent)                 AS max_rent,
       SUM(monthly_rent)                 AS monthly_income
FROM v_student_housing
WHERE DATE '2025-12-01' >= start_date
  AND DATE '2025-12-01' <  end_date
GROUP BY campus
ORDER BY monthly_income DESC;

-- ---------------------------------------------------------------------
-- Query 1.2 - Dorm managers with the most residents on the reference date
-- The 10 managers with the heaviest load, with a phone to reach them.
-- ---------------------------------------------------------------------
SELECT manager_id,
       manager_name,
       manager_phone,
       COUNT(DISTINCT building_id)       AS buildings,
       COUNT(*)                          AS residents,
       SUM(monthly_rent)                 AS monthly_rent_collected
FROM v_student_housing
WHERE DATE '2025-12-01' >= start_date
  AND DATE '2025-12-01' <  end_date
GROUP BY manager_id, manager_name, manager_phone
ORDER BY residents DESC, manager_id
LIMIT 10;


-- =====================================================================
-- VIEW 2 - HR unit: v_employee_profile
-- One row for every staff member of the college (HR employees and
-- welfare staff): department, role, seniority, salary, training and attendance.
-- Joins STAFF_MEMBER, DEPARTMENT, the four role tables,
-- EMPLOYEE_TRAINING and ATTENDANCE_RECORD.
-- =====================================================================

CREATE OR REPLACE VIEW v_employee_profile AS
SELECT s.staff_id,
       s.first_name || ' ' || s.last_name                   AS full_name,
       d.department_id,
       d.department_name,
       CASE
         WHEN ac.staff_id IS NOT NULL THEN 'Academic'
         WHEN ad.staff_id IS NOT NULL THEN 'Administrative'
         WHEN dm.staff_id IS NOT NULL THEN 'Dorm manager'
         WHEN c.staff_id  IS NOT NULL THEN 'Cashier'
       END                                                  AS staff_type,
       s.hire_date,
       EXTRACT(YEAR FROM age(CURRENT_DATE, s.hire_date))::int AS seniority_years,
       s.base_salary,
       COALESCE(t.trainings, 0)                             AS trainings_completed,
       t.last_training                                      AS last_training_date,
       COALESCE(w.days_worked, 0)                           AS days_worked,
       w.avg_hours_per_day
FROM STAFF_MEMBER s
JOIN department d               ON d.department_id = s.department_id
LEFT JOIN academic_staff       ac ON ac.staff_id = s.staff_id
LEFT JOIN administrative_staff ad ON ad.staff_id = s.staff_id
LEFT JOIN DORM_MANAGER         dm ON dm.staff_id = s.staff_id
LEFT JOIN CASHIER              c  ON c.staff_id  = s.staff_id
-- aggregated before the join, so one staff member stays one row
LEFT JOIN (SELECT staff_id,
                  COUNT(*)             AS trainings,
                  MAX(completion_date) AS last_training
           FROM employee_training
           GROUP BY staff_id) t ON t.staff_id = s.staff_id
LEFT JOIN (SELECT staff_id,
                  COUNT(*) AS days_worked,
                  ROUND(AVG(EXTRACT(EPOCH FROM (clock_out_time - clock_in_time)) / 3600), 2)
                           AS avg_hours_per_day
           FROM attendance_record
           GROUP BY staff_id) w ON w.staff_id = s.staff_id;

-- Sample of the view: every 250th staff member, so all four staff types appear
SELECT * FROM v_employee_profile
WHERE staff_id % 250 = 1
ORDER BY staff_id
LIMIT 10;

-- ---------------------------------------------------------------------
-- Query 2.1 - Salary and training by staff type
-- Compares the four kinds of staff the college now has in one system.
-- ---------------------------------------------------------------------
SELECT staff_type,
       COUNT(*)                                   AS employees,
       ROUND(AVG(seniority_years), 1)             AS avg_seniority,
       ROUND(AVG(base_salary), 2)                 AS avg_salary,
       SUM(base_salary)                           AS monthly_payroll,
       ROUND(AVG(trainings_completed), 1)         AS avg_trainings,
       ROUND(AVG(avg_hours_per_day), 2)           AS avg_daily_hours
FROM v_employee_profile
GROUP BY staff_type
ORDER BY monthly_payroll DESC;

-- ---------------------------------------------------------------------
-- Query 2.2 - Training compliance: departments with the most employees
-- who have had no training in the last two years (or never).
-- HR uses this list to plan the next round of courses.
-- ---------------------------------------------------------------------
SELECT department_name,
       COUNT(*)                                             AS employees,
       COUNT(*) FILTER (WHERE last_training_date IS NULL
                           OR last_training_date < CURRENT_DATE - INTERVAL '2 years')
                                                            AS need_training,
       ROUND(100.0 * COUNT(*) FILTER (WHERE last_training_date IS NULL
                           OR last_training_date < CURRENT_DATE - INTERVAL '2 years')
             / COUNT(*), 1)                                 AS need_training_pct
FROM v_employee_profile
GROUP BY department_name
HAVING COUNT(*) FILTER (WHERE last_training_date IS NULL
                           OR last_training_date < CURRENT_DATE - INTERVAL '2 years') > 0
ORDER BY need_training DESC, department_name
LIMIT 10;
