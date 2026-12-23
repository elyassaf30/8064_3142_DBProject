-- =====================================================================
--  Stage C - Integrate.sql
--  Integration of the Student Welfare unit (ours) with the HR unit
--  (the backup we received: collegeDB).
--
--  No table is created again. The HR tables are restored from their
--  backup into our database, and from there everything is done with
--  ALTER TABLE, INSERT ... SELECT, UPDATE and DROP.
--
--  Step 0 runs in the shell, before this file:
--    docker cp "Stage B/backup2.backup"          PostgreSQL_DB:/tmp/ours.backup
--    docker cp "Stage C/backup_hr_unit.backup"   PostgreSQL_DB:/tmp/hr.backup
--    docker exec PostgreSQL_DB createdb   -U <user> welfare_integrated
--    docker exec PostgreSQL_DB pg_restore -U <user> -d welfare_integrated --no-owner --no-privileges /tmp/ours.backup
--    docker exec PostgreSQL_DB pg_restore -U <user> -d welfare_integrated --no-owner --no-privileges /tmp/hr.backup
--
--  After step 0 the database holds both systems side by side:
--    ours : STAFF_MEMBER, DORM_MANAGER, CASHIER, STUDENT, BUILDING, ROOM, ASSIGNED_TO,
--           GYM_MEMBERSHIP, TUTORING_SESSION, MENU_CATEGORY, MENU_ITEM, MEAL_PURCHASE, INCLUDES
--    HR   : employee, administrativestaff, academicstaff, department,
--           trainingcourse, employee_training, attendancerecord
--  (No table or constraint name exists in both, so the two restores do not clash.)
--
--  The whole file runs as one transaction: if any step fails, nothing changes.
-- =====================================================================

BEGIN;

-- =====================================================================
-- Part 1 - Naming: HR tables and columns get our convention (snake_case)
-- Decision 1 in the report. Only names change; data and constraints stay.
-- =====================================================================

ALTER TABLE department RENAME COLUMN departmentid   TO department_id;
ALTER TABLE department RENAME COLUMN departmentname TO department_name;
ALTER TABLE department RENAME CONSTRAINT department_pkey                TO pk_department;
ALTER TABLE department RENAME CONSTRAINT department_departmentname_key  TO uq_department_name;

ALTER TABLE trainingcourse RENAME TO training_course;
ALTER TABLE training_course RENAME COLUMN courseid     TO course_id;
ALTER TABLE training_course RENAME COLUMN coursename   TO course_name;
ALTER TABLE training_course RENAME COLUMN providername TO provider_name;
ALTER TABLE training_course RENAME CONSTRAINT trainingcourse_pkey           TO pk_training_course;
ALTER TABLE training_course RENAME CONSTRAINT trainingcourse_coursename_key TO uq_training_course_name;

ALTER TABLE administrativestaff RENAME TO administrative_staff;
ALTER TABLE administrative_staff RENAME COLUMN employeeid      TO staff_id;
ALTER TABLE administrative_staff RENAME COLUMN officenumber    TO office_number;
ALTER TABLE administrative_staff RENAME COLUMN managementlevel TO management_level;
ALTER TABLE administrative_staff RENAME CONSTRAINT administrativestaff_pkey TO pk_administrative_staff;

ALTER TABLE academicstaff RENAME TO academic_staff;
ALTER TABLE academic_staff RENAME COLUMN employeeid    TO staff_id;
ALTER TABLE academic_staff RENAME COLUMN researchfield TO research_field;
ALTER TABLE academic_staff RENAME COLUMN tenurestatus  TO tenure_status;
ALTER TABLE academic_staff RENAME CONSTRAINT academicstaff_pkey TO pk_academic_staff;

ALTER TABLE attendancerecord RENAME TO attendance_record;
ALTER TABLE attendance_record RENAME COLUMN employeeid   TO staff_id;
ALTER TABLE attendance_record RENAME COLUMN recordid     TO record_id;
ALTER TABLE attendance_record RENAME COLUMN workdate     TO work_date;
ALTER TABLE attendance_record RENAME COLUMN clockintime  TO clock_in_time;
ALTER TABLE attendance_record RENAME COLUMN clockouttime TO clock_out_time;
ALTER TABLE attendance_record RENAME CONSTRAINT uq_employee_workdate TO uq_attendance_staff_date;

ALTER TABLE employee_training RENAME COLUMN employeeid     TO staff_id;
ALTER TABLE employee_training RENAME COLUMN courseid       TO course_id;
ALTER TABLE employee_training RENAME COLUMN completiondate TO completion_date;


-- =====================================================================
-- Part 2 - ID collision: HR employee ids (1-1000) overlap our staff ids (1-1201)
-- Decision 3: every HR employee id moves up by 2000 (-> 2001-3000).
-- All HR foreign keys to employee are ON UPDATE CASCADE, so this one UPDATE
-- also updates administrative_staff, academic_staff, attendance_record
-- and employee_training.
-- =====================================================================

UPDATE employee
SET employeeid = employeeid + 2000;


-- =====================================================================
-- Part 3 - STAFF_MEMBER becomes the merged superclass (STAFF_MEMBER + EMPLOYEE)
-- Decision 2. New columns come from EMPLOYEE; some of our rules are relaxed.
-- =====================================================================

ALTER TABLE STAFF_MEMBER
  -- HR names are up to 50 characters, ours were up to 30
  ALTER COLUMN first_name TYPE VARCHAR(50),
  ALTER COLUMN last_name  TYPE VARCHAR(50),

  -- HR does not keep a phone number for its employees (decision 5)
  ALTER COLUMN phone DROP NOT NULL,

  -- names: letters only -> letters and digits (HR has names like "Test501", decision 6)
  DROP CONSTRAINT chk_staff_first_name,
  DROP CONSTRAINT chk_staff_last_name,
  ADD  CONSTRAINT chk_staff_first_name CHECK (first_name ~ '^[[:alnum:]]+([ ''-][[:alnum:]]+)*$'),
  ADD  CONSTRAINT chk_staff_last_name  CHECK (last_name  ~ '^[[:alnum:]]+([ ''-][[:alnum:]]+)*$'),

  -- new attributes from EMPLOYEE
  ADD COLUMN id_number      VARCHAR(9),
  ADD COLUMN base_salary    NUMERIC(10,2),
  ADD COLUMN department_id  INT,

  ADD CONSTRAINT uq_staff_id_number   UNIQUE (id_number),
  ADD CONSTRAINT chk_staff_id_number  CHECK (id_number ~ '^[0-9]{9}$'),
  ADD CONSTRAINT chk_staff_salary     CHECK (base_salary >= 5000),
  ADD CONSTRAINT fk_staff_department  FOREIGN KEY (department_id)
      REFERENCES department (department_id) ON DELETE RESTRICT;


-- =====================================================================
-- Part 4 - Our staff get a department and a salary (decision 4)
-- =====================================================================

-- The Student Welfare unit becomes a department in the HR system
INSERT INTO department (department_id, department_name, budget)
VALUES (601, 'Student Welfare', 4500000.00);

UPDATE STAFF_MEMBER
SET department_id = 601
WHERE staff_id IN (SELECT staff_id FROM DORM_MANAGER
                   UNION
                   SELECT staff_id FROM CASHIER);

-- Our unit did not record salaries. HR needs one for every employee,
-- so the starting salary is set by role and grows with seniority.
UPDATE STAFF_MEMBER s
SET base_salary = 12000 + 250 * EXTRACT(YEAR FROM age(CURRENT_DATE, s.hire_date))
WHERE s.staff_id IN (SELECT staff_id FROM DORM_MANAGER);

UPDATE STAFF_MEMBER s
SET base_salary = 7500 + 150 * EXTRACT(YEAR FROM age(CURRENT_DATE, s.hire_date))
WHERE s.staff_id IN (SELECT staff_id FROM CASHIER);


-- =====================================================================
-- Part 5 - Move the HR employees into STAFF_MEMBER
-- employeetype is not copied: it is known from the subclass tables (decision 7).
-- =====================================================================

INSERT INTO STAFF_MEMBER (staff_id, first_name, last_name, phone, hire_date,
                          id_number, base_salary, department_id)
SELECT employeeid, firstname, lastname, NULL, hiredate,
       id_number, basesalary, departmentid
FROM employee;


-- =====================================================================
-- Part 6 - HR subclasses and child tables now point to STAFF_MEMBER
-- =====================================================================

ALTER TABLE administrative_staff
  DROP CONSTRAINT fk_admin_employee,
  ADD  CONSTRAINT fk_admin_staff FOREIGN KEY (staff_id)
       REFERENCES STAFF_MEMBER (staff_id) ON DELETE CASCADE;

ALTER TABLE academic_staff
  DROP CONSTRAINT fk_academic_employee,
  ADD  CONSTRAINT fk_academic_staff FOREIGN KEY (staff_id)
       REFERENCES STAFF_MEMBER (staff_id) ON DELETE CASCADE;

ALTER TABLE attendance_record
  DROP CONSTRAINT fk_attendance_employee,
  ADD  CONSTRAINT fk_attendance_staff FOREIGN KEY (staff_id)
       REFERENCES STAFF_MEMBER (staff_id) ON DELETE CASCADE;

ALTER TABLE employee_training
  DROP CONSTRAINT fk_et_employee,
  ADD  CONSTRAINT fk_training_staff FOREIGN KEY (staff_id)
       REFERENCES STAFF_MEMBER (staff_id) ON DELETE CASCADE;

ALTER TABLE employee_training
  RENAME CONSTRAINT fk_et_course TO fk_training_course;


-- =====================================================================
-- Part 7 - EMPLOYEE is no longer needed
-- Safety check first: every employee arrived in STAFF_MEMBER with the same data.
-- =====================================================================

DO $$
DECLARE missing INT;
BEGIN
  SELECT COUNT(*) INTO missing
  FROM employee e
  WHERE NOT EXISTS (SELECT 1 FROM STAFF_MEMBER s
                    WHERE s.staff_id      = e.employeeid
                      AND s.id_number     = e.id_number
                      AND s.base_salary   = e.basesalary
                      AND s.department_id = e.departmentid);
  IF missing > 0 THEN
    RAISE EXCEPTION '% employees were not copied to STAFF_MEMBER', missing;
  END IF;
END $$;

DROP TABLE employee;   -- its FK to department and its index go with it

-- Every staff member now has a department and a salary
ALTER TABLE STAFF_MEMBER
  ALTER COLUMN department_id SET NOT NULL,
  ALTER COLUMN base_salary   SET NOT NULL;

-- Replaces idx_employee_departmentid, which was dropped with EMPLOYEE
CREATE INDEX idx_staff_department ON STAFF_MEMBER (department_id);

COMMIT;


-- =====================================================================
-- Checks after the integration
-- =====================================================================

-- Rows in every table
SELECT 'staff_member' AS table_name, COUNT(*) AS row_count FROM STAFF_MEMBER
UNION ALL SELECT 'dorm_manager',         COUNT(*) FROM DORM_MANAGER
UNION ALL SELECT 'cashier',              COUNT(*) FROM CASHIER
UNION ALL SELECT 'administrative_staff', COUNT(*) FROM administrative_staff
UNION ALL SELECT 'academic_staff',       COUNT(*) FROM academic_staff
UNION ALL SELECT 'department',           COUNT(*) FROM department
UNION ALL SELECT 'training_course',      COUNT(*) FROM training_course
UNION ALL SELECT 'employee_training',    COUNT(*) FROM employee_training
UNION ALL SELECT 'attendance_record',    COUNT(*) FROM attendance_record
UNION ALL SELECT 'student',              COUNT(*) FROM STUDENT
UNION ALL SELECT 'building',             COUNT(*) FROM BUILDING
UNION ALL SELECT 'room',                 COUNT(*) FROM ROOM
UNION ALL SELECT 'assigned_to',          COUNT(*) FROM ASSIGNED_TO
UNION ALL SELECT 'gym_membership',       COUNT(*) FROM GYM_MEMBERSHIP
UNION ALL SELECT 'tutoring_session',     COUNT(*) FROM TUTORING_SESSION
UNION ALL SELECT 'menu_category',        COUNT(*) FROM MENU_CATEGORY
UNION ALL SELECT 'menu_item',            COUNT(*) FROM MENU_ITEM
UNION ALL SELECT 'meal_purchase',        COUNT(*) FROM MEAL_PURCHASE
UNION ALL SELECT 'includes',             COUNT(*) FROM INCLUDES;

-- Staff by role: each staff member belongs to exactly one of the four roles
SELECT CASE
         WHEN dm.staff_id IS NOT NULL THEN 'Dorm manager'
         WHEN c.staff_id  IS NOT NULL THEN 'Cashier'
         WHEN ad.staff_id IS NOT NULL THEN 'Administrative'
         WHEN ac.staff_id IS NOT NULL THEN 'Academic'
         ELSE 'No role'
       END                                  AS role,
       COUNT(*)                             AS staff,
       MIN(s.staff_id)                      AS first_id,
       MAX(s.staff_id)                      AS last_id,
       ROUND(AVG(s.base_salary), 2)         AS avg_salary
FROM STAFF_MEMBER s
LEFT JOIN DORM_MANAGER         dm ON dm.staff_id = s.staff_id
LEFT JOIN CASHIER              c  ON c.staff_id  = s.staff_id
LEFT JOIN administrative_staff ad ON ad.staff_id = s.staff_id
LEFT JOIN academic_staff       ac ON ac.staff_id = s.staff_id
GROUP BY role
ORDER BY first_id;
