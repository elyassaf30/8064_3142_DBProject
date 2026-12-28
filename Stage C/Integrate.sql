-- =====================================================================
--  Stage C - Integrate.sql
--  Integration by MIGRATION (option B): a new database, college_db, is
--  built with the integrated schema, and all the data of both original
--  systems is moved into it.
--
--    source 1 : welfare_db  - Student Welfare unit (ours, end of Stage B, backup2)
--    source 2 : hr_db       - HR unit (the backup we received, collegeDB)
--    target   : college_db  - the new integrated system
--
--  The two source databases are not changed.
--  The data is read from them through postgres_fdw (foreign tables).
--
--  Step 0 runs in the shell, before this file:
--    docker cp "Stage B/backup2.backup"        PostgreSQL_DB:/tmp/ours.backup
--    docker cp "Stage C/backup_hr_unit.backup" PostgreSQL_DB:/tmp/hr.backup
--    docker exec PostgreSQL_DB createdb   -U <user> welfare_db
--    docker exec PostgreSQL_DB pg_restore -U <user> -d welfare_db --no-owner --no-privileges /tmp/ours.backup
--    docker exec PostgreSQL_DB createdb   -U <user> hr_db
--    docker exec PostgreSQL_DB pg_restore -U <user> -d hr_db      --no-owner --no-privileges /tmp/hr.backup
--    docker exec PostgreSQL_DB createdb   -U <user> college_db
--  Then run this file while connected to college_db.
--
--  The whole file runs as one transaction: if any step fails, nothing is created.
-- =====================================================================

BEGIN;

-- =====================================================================
-- Part 1 - Connect to the two source systems (postgres_fdw)
-- =====================================================================

CREATE EXTENSION IF NOT EXISTS btree_gist;     -- needed for the EXCLUDE constraints
CREATE EXTENSION IF NOT EXISTS postgres_fdw;   -- needed only during the migration

CREATE SERVER src_welfare_server FOREIGN DATA WRAPPER postgres_fdw
  OPTIONS (host 'localhost', port '5432', dbname 'welfare_db');
CREATE SERVER src_hr_server FOREIGN DATA WRAPPER postgres_fdw
  OPTIONS (host 'localhost', port '5432', dbname 'hr_db');

-- Connect to the sources as the user who runs this file
DO $$
BEGIN
  EXECUTE format('CREATE USER MAPPING FOR CURRENT_USER SERVER src_welfare_server
                  OPTIONS (user %L, password_required ''false'')', current_user);
  EXECUTE format('CREATE USER MAPPING FOR CURRENT_USER SERVER src_hr_server
                  OPTIONS (user %L, password_required ''false'')', current_user);
END $$;

-- Every source table appears here as a foreign table (read-only copy of the link)
CREATE SCHEMA src_welfare;
CREATE SCHEMA src_hr;
IMPORT FOREIGN SCHEMA public FROM SERVER src_welfare_server INTO src_welfare;
IMPORT FOREIGN SCHEMA public FROM SERVER src_hr_server     INTO src_hr;


-- =====================================================================
-- Part 2 - The integrated schema (from the integrated ERD)
-- Our tables keep their Stage B definition (including the Stage B
-- constraints and indexes). HR tables get our naming convention.
-- =====================================================================

-- ---------------------------------------------------------------------
-- From HR: DEPARTMENT, TRAINING_COURSE
-- ---------------------------------------------------------------------
CREATE TABLE department
(
  department_id    INT            NOT NULL,
  department_name  VARCHAR(100)   NOT NULL,
  budget           NUMERIC(12,2)  NOT NULL,
  CONSTRAINT pk_department          PRIMARY KEY (department_id),
  CONSTRAINT uq_department_name     UNIQUE (department_name),
  CONSTRAINT chk_department_budget  CHECK (budget >= 0)
);

CREATE TABLE training_course
(
  course_id      INT           NOT NULL,
  course_name    VARCHAR(150)  NOT NULL,
  provider_name  VARCHAR(100)  NOT NULL,
  CONSTRAINT pk_training_course       PRIMARY KEY (course_id),
  CONSTRAINT uq_training_course_name  UNIQUE (course_name)
);

-- ---------------------------------------------------------------------
-- STAFF_MEMBER = our STAFF_MEMBER + HR EMPLOYEE (one superclass)
-- ---------------------------------------------------------------------
CREATE TABLE staff_member
(
  staff_id       INT            NOT NULL,
  first_name     VARCHAR(50)    NOT NULL,          -- HR names are up to 50 characters
  last_name      VARCHAR(50)    NOT NULL,
  phone          VARCHAR(10),                      -- HR has no phone numbers (decision 5)
  hire_date      DATE           NOT NULL,
  id_number      VARCHAR(9),                       -- from HR; we have no ID numbers (decision 5)
  base_salary    NUMERIC(10,2)  NOT NULL,          -- from HR (decision 4)
  department_id  INT            NOT NULL,          -- relationship "works_in" (N:1)
  CONSTRAINT pk_staff_member        PRIMARY KEY (staff_id),
  CONSTRAINT uq_staff_phone         UNIQUE (phone),
  CONSTRAINT uq_staff_id_number     UNIQUE (id_number),
  CONSTRAINT fk_staff_department    FOREIGN KEY (department_id)
      REFERENCES department (department_id) ON DELETE RESTRICT,
  CONSTRAINT chk_staff_id           CHECK (staff_id > 0),
  -- letters and digits (HR has names like "Test501", decision 6)
  CONSTRAINT chk_staff_first_name   CHECK (first_name ~ '^[[:alnum:]]+([ ''-][[:alnum:]]+)*$'),
  CONSTRAINT chk_staff_last_name    CHECK (last_name  ~ '^[[:alnum:]]+([ ''-][[:alnum:]]+)*$'),
  CONSTRAINT chk_staff_phone        CHECK (phone ~ '^0[0-9]{8,9}$'),
  CONSTRAINT chk_staff_hire_date    CHECK (hire_date BETWEEN DATE '1970-01-01' AND CURRENT_DATE),
  CONSTRAINT chk_staff_id_number    CHECK (id_number ~ '^[0-9]{9}$'),
  CONSTRAINT chk_staff_salary       CHECK (base_salary >= 5000)
);

CREATE INDEX idx_staff_department ON staff_member (department_id);

-- ---------------------------------------------------------------------
-- The four subclasses of STAFF_MEMBER (disjoint)
-- ---------------------------------------------------------------------
CREATE TABLE dorm_manager
(
  staff_id         INT          NOT NULL,
  emergency_phone  VARCHAR(10)  NOT NULL,
  CONSTRAINT pk_dorm_manager        PRIMARY KEY (staff_id),
  CONSTRAINT fk_dorm_manager_staff  FOREIGN KEY (staff_id)
      REFERENCES staff_member (staff_id) ON DELETE CASCADE,
  CONSTRAINT chk_dm_emergency_phone CHECK (emergency_phone ~ '^0[0-9]{8,9}$')
);

CREATE TABLE cashier
(
  staff_id         INT          NOT NULL,
  register_number  INT          NOT NULL,
  shift            VARCHAR(10)  NOT NULL,
  CONSTRAINT pk_cashier            PRIMARY KEY (staff_id),
  CONSTRAINT fk_cashier_staff      FOREIGN KEY (staff_id)
      REFERENCES staff_member (staff_id) ON DELETE CASCADE,
  CONSTRAINT chk_cashier_register  CHECK (register_number BETWEEN 1 AND 50),
  CONSTRAINT chk_cashier_shift     CHECK (shift IN ('morning', 'evening', 'night'))
);

CREATE TABLE administrative_staff
(
  staff_id          INT          NOT NULL,
  office_number     VARCHAR(50)  NOT NULL,
  management_level  VARCHAR(30)  NOT NULL,
  CONSTRAINT pk_administrative_staff  PRIMARY KEY (staff_id),
  CONSTRAINT fk_admin_staff           FOREIGN KEY (staff_id)
      REFERENCES staff_member (staff_id) ON DELETE CASCADE,
  CONSTRAINT chk_admin_mgmt_level     CHECK (management_level IN
      ('Entry', 'Junior', 'Mid', 'Senior', 'Director', 'Head of Administration'))
);

CREATE TABLE academic_staff
(
  staff_id        INT           NOT NULL,
  research_field  VARCHAR(100)  NOT NULL,
  tenure_status   VARCHAR(20)   NOT NULL,
  CONSTRAINT pk_academic_staff    PRIMARY KEY (staff_id),
  CONSTRAINT fk_academic_staff    FOREIGN KEY (staff_id)
      REFERENCES staff_member (staff_id) ON DELETE CASCADE,
  CONSTRAINT chk_academic_tenure  CHECK (tenure_status IN
      ('Tenured', 'Tenure-Track', 'Adjunct', 'Visiting Professor', 'Emeritus'))
);

-- ---------------------------------------------------------------------
-- From HR: attendance (weak entity) and training (M:N relationship)
-- ---------------------------------------------------------------------
CREATE TABLE attendance_record
(
  staff_id        INT   NOT NULL,
  record_id       INT   NOT NULL,
  work_date       DATE  NOT NULL,
  clock_in_time   TIME  NOT NULL,
  clock_out_time  TIME,
  CONSTRAINT pk_attendance             PRIMARY KEY (staff_id, record_id),
  CONSTRAINT uq_attendance_staff_date  UNIQUE (staff_id, work_date),
  CONSTRAINT fk_attendance_staff       FOREIGN KEY (staff_id)
      REFERENCES staff_member (staff_id) ON DELETE CASCADE,
  CONSTRAINT chk_attendance_date       CHECK (work_date <= CURRENT_DATE),
  CONSTRAINT chk_attendance_times      CHECK (clock_out_time IS NULL OR clock_out_time >= clock_in_time),
  CONSTRAINT chk_reasonable_clockin    CHECK (clock_in_time BETWEEN TIME '05:00' AND TIME '16:00')
);

CREATE INDEX idx_attendance_workdate ON attendance_record (work_date);

CREATE TABLE employee_training
(
  staff_id         INT   NOT NULL,
  course_id        INT   NOT NULL,
  completion_date  DATE  NOT NULL,
  CONSTRAINT pk_employee_training     PRIMARY KEY (staff_id, course_id, completion_date),
  CONSTRAINT fk_training_staff        FOREIGN KEY (staff_id)
      REFERENCES staff_member (staff_id) ON DELETE CASCADE,
  CONSTRAINT fk_training_course       FOREIGN KEY (course_id)
      REFERENCES training_course (course_id) ON DELETE CASCADE,
  CONSTRAINT chk_et_completion_date   CHECK (completion_date <= CURRENT_DATE)
);

CREATE INDEX idx_training_completiondate ON employee_training (completion_date);

-- ---------------------------------------------------------------------
-- From Student Welfare: unchanged since Stage B
-- ---------------------------------------------------------------------
CREATE TABLE student
(
  student_id  INT           NOT NULL,
  first_name  VARCHAR(30)   NOT NULL,
  last_name   VARCHAR(30)   NOT NULL,
  phone       VARCHAR(10)   NOT NULL,
  email       VARCHAR(100)  NOT NULL,
  birth_date  DATE          NOT NULL,
  CONSTRAINT pk_student              PRIMARY KEY (student_id),
  CONSTRAINT uq_student_phone        UNIQUE (phone),
  CONSTRAINT uq_student_email        UNIQUE (email),
  CONSTRAINT chk_student_id          CHECK (student_id > 0),
  CONSTRAINT chk_student_first_name  CHECK (first_name ~ '^[[:alpha:]]+([ ''-][[:alpha:]]+)*$'),
  CONSTRAINT chk_student_last_name   CHECK (last_name  ~ '^[[:alpha:]]+([ ''-][[:alpha:]]+)*$'),
  CONSTRAINT chk_student_phone       CHECK (phone ~ '^0[0-9]{8,9}$'),
  CONSTRAINT chk_student_email       CHECK (email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$'),
  CONSTRAINT chk_student_birth_date  CHECK (birth_date >= DATE '1940-01-01'
                                            AND birth_date <= CURRENT_DATE - INTERVAL '16 years')
);

CREATE TABLE building
(
  building_id    INT          NOT NULL,
  building_name  VARCHAR(50)  NOT NULL,
  campus         VARCHAR(50)  NOT NULL,
  num_floors     INT          NOT NULL,
  manager_id     INT          NOT NULL,
  CONSTRAINT pk_building           PRIMARY KEY (building_id),
  CONSTRAINT uq_building_name      UNIQUE (campus, building_name),
  CONSTRAINT fk_building_manager   FOREIGN KEY (manager_id)
      REFERENCES dorm_manager (staff_id) ON DELETE RESTRICT,
  CONSTRAINT chk_building_id       CHECK (building_id > 0),
  CONSTRAINT chk_building_floors   CHECK (num_floors BETWEEN 1 AND 30)
);

CREATE TABLE room
(
  building_id   INT  NOT NULL,
  room_number   INT  NOT NULL,
  floor         INT  NOT NULL,
  capacity      INT  NOT NULL,
  CONSTRAINT pk_room                 PRIMARY KEY (building_id, room_number),
  CONSTRAINT fk_room_building        FOREIGN KEY (building_id)
      REFERENCES building (building_id) ON DELETE CASCADE,
  CONSTRAINT chk_room_number         CHECK (room_number > 0),
  CONSTRAINT chk_room_floor          CHECK (floor BETWEEN 0 AND 30),
  CONSTRAINT chk_room_capacity       CHECK (capacity BETWEEN 1 AND 6),
  CONSTRAINT chk_room_number_floor   CHECK (room_number / 100 = floor)          -- Stage B
);

CREATE TABLE assigned_to
(
  student_id    INT           NOT NULL,
  building_id   INT           NOT NULL,
  room_number   INT           NOT NULL,
  start_date    DATE          NOT NULL,
  end_date      DATE          NOT NULL,
  monthly_rent  NUMERIC(7,2)  NOT NULL,
  CONSTRAINT pk_assigned_to        PRIMARY KEY (student_id, building_id, room_number, start_date),
  CONSTRAINT fk_assigned_student   FOREIGN KEY (student_id)
      REFERENCES student (student_id) ON DELETE RESTRICT,
  CONSTRAINT fk_assigned_room      FOREIGN KEY (building_id, room_number)
      REFERENCES room (building_id, room_number) ON DELETE RESTRICT,
  CONSTRAINT chk_assigned_dates    CHECK (end_date > start_date),
  CONSTRAINT chk_assigned_start    CHECK (start_date >= DATE '2000-01-01'),
  CONSTRAINT chk_assigned_rent     CHECK (monthly_rent > 0 AND monthly_rent <= 10000),
  CONSTRAINT ex_assigned_no_overlap EXCLUDE USING gist (
      student_id WITH =,
      daterange(start_date, end_date) WITH &&
  )
);

CREATE TABLE gym_membership
(
  membership_id  INT   NOT NULL,
  start_date     DATE  NOT NULL,
  end_date       DATE  NOT NULL,
  student_id     INT   NOT NULL,
  CONSTRAINT pk_gym_membership     PRIMARY KEY (membership_id),
  CONSTRAINT fk_gym_student        FOREIGN KEY (student_id)
      REFERENCES student (student_id) ON DELETE CASCADE,
  CONSTRAINT chk_gym_id            CHECK (membership_id > 0),
  CONSTRAINT chk_gym_dates         CHECK (end_date > start_date),
  CONSTRAINT chk_gym_start         CHECK (start_date >= DATE '2000-01-01'),
  CONSTRAINT chk_gym_plan          CHECK (                                     -- Stage B
         (end_date - start_date) BETWEEN 28  AND 31
      OR (end_date - start_date) BETWEEN 87  AND 92
      OR (end_date - start_date) BETWEEN 178 AND 184
      OR (end_date - start_date) BETWEEN 362 AND 366),
  CONSTRAINT ex_gym_no_overlap     EXCLUDE USING gist (
      student_id WITH =,
      daterange(start_date, end_date) WITH &&
  )
);

CREATE TABLE tutoring_session
(
  session_id    INT           NOT NULL,
  course_name   VARCHAR(60)   NOT NULL,
  session_date  DATE          NOT NULL,
  hours         NUMERIC(3,1)  NOT NULL,
  tutor_id      INT           NOT NULL,
  tutee_id      INT           NOT NULL,
  CONSTRAINT pk_tutoring_session      PRIMARY KEY (session_id),
  CONSTRAINT fk_tutoring_tutor        FOREIGN KEY (tutor_id)
      REFERENCES student (student_id) ON DELETE RESTRICT,
  CONSTRAINT fk_tutoring_tutee        FOREIGN KEY (tutee_id)
      REFERENCES student (student_id) ON DELETE RESTRICT,
  CONSTRAINT chk_tutoring_id          CHECK (session_id > 0),
  CONSTRAINT chk_tutoring_course      CHECK (length(trim(course_name)) > 0),
  CONSTRAINT chk_tutoring_hours       CHECK (hours > 0 AND hours <= 8),
  CONSTRAINT chk_tutoring_max_4_hours CHECK (hours <= 4),                     -- Stage B
  CONSTRAINT chk_tutoring_date        CHECK (session_date >= DATE '2000-01-01'),
  CONSTRAINT chk_tutoring_not_self    CHECK (tutor_id <> tutee_id)
);

CREATE TABLE menu_category
(
  category_id    INT          NOT NULL,
  category_name  VARCHAR(30)  NOT NULL,
  CONSTRAINT pk_menu_category      PRIMARY KEY (category_id),
  CONSTRAINT uq_menu_category_name UNIQUE (category_name),
  CONSTRAINT chk_menu_category_id  CHECK (category_id > 0)
);

CREATE TABLE menu_item
(
  item_id        INT           NOT NULL,
  item_name      VARCHAR(50)   NOT NULL,
  price          NUMERIC(6,2)  NOT NULL,
  is_vegetarian  BOOLEAN       NOT NULL DEFAULT FALSE,
  category_id    INT           NOT NULL,
  CONSTRAINT pk_menu_item          PRIMARY KEY (item_id),
  CONSTRAINT uq_menu_item_name     UNIQUE (item_name),
  CONSTRAINT fk_menu_item_category FOREIGN KEY (category_id)
      REFERENCES menu_category (category_id) ON DELETE RESTRICT,
  CONSTRAINT chk_menu_item_id      CHECK (item_id > 0),
  CONSTRAINT chk_menu_item_price   CHECK (price > 0 AND price <= 500)
);

CREATE TABLE meal_purchase
(
  purchase_id     INT          NOT NULL,
  purchase_date   DATE         NOT NULL DEFAULT CURRENT_DATE,
  payment_method  VARCHAR(20)  NOT NULL,
  student_id      INT          NOT NULL,
  cashier_id      INT          NOT NULL,
  CONSTRAINT pk_meal_purchase      PRIMARY KEY (purchase_id),
  CONSTRAINT fk_purchase_student   FOREIGN KEY (student_id)
      REFERENCES student (student_id) ON DELETE RESTRICT,
  CONSTRAINT fk_purchase_cashier   FOREIGN KEY (cashier_id)
      REFERENCES cashier (staff_id) ON DELETE RESTRICT,
  CONSTRAINT chk_purchase_id       CHECK (purchase_id > 0),
  CONSTRAINT chk_purchase_date     CHECK (purchase_date BETWEEN DATE '2000-01-01' AND CURRENT_DATE),
  CONSTRAINT chk_purchase_payment  CHECK (payment_method IN ('cash', 'credit_card', 'student_card', 'mobile'))
);

CREATE TABLE includes
(
  purchase_id  INT  NOT NULL,
  item_id      INT  NOT NULL,
  quantity     INT  NOT NULL DEFAULT 1,
  CONSTRAINT pk_includes           PRIMARY KEY (purchase_id, item_id),
  CONSTRAINT fk_includes_purchase  FOREIGN KEY (purchase_id)
      REFERENCES meal_purchase (purchase_id) ON DELETE CASCADE,
  CONSTRAINT fk_includes_item      FOREIGN KEY (item_id)
      REFERENCES menu_item (item_id) ON DELETE RESTRICT,
  CONSTRAINT chk_includes_quantity CHECK (quantity BETWEEN 1 AND 20)
);

-- Stage B indexes
CREATE INDEX idx_includes_item    ON includes (item_id);
CREATE INDEX idx_purchase_cashier ON meal_purchase (cashier_id);
CREATE INDEX idx_purchase_date    ON meal_purchase (purchase_date);


-- =====================================================================
-- Part 3 - Move the data (parents before children)
-- =====================================================================

-- Departments: all of HR + a new department for the Student Welfare unit (decision 4)
INSERT INTO department (department_id, department_name, budget)
SELECT departmentid, departmentname, budget
FROM src_hr.department;

INSERT INTO department (department_id, department_name, budget)
VALUES (601, 'Student Welfare', 4500000.00);        -- HR department ids end at 600

INSERT INTO training_course (course_id, course_name, provider_name)
SELECT courseid, coursename, providername
FROM src_hr.trainingcourse;

-- Staff 1: our staff keep their ids (1-1201), get the welfare department
-- and a salary by role and seniority (decision 4)
INSERT INTO staff_member (staff_id, first_name, last_name, phone, hire_date,
                          id_number, base_salary, department_id)
SELECT s.staff_id, s.first_name, s.last_name, s.phone, s.hire_date,
       NULL,
       CASE
         WHEN EXISTS (SELECT 1 FROM src_welfare.dorm_manager d WHERE d.staff_id = s.staff_id)
           THEN 12000 + 250 * EXTRACT(YEAR FROM age(CURRENT_DATE, s.hire_date))
         ELSE    7500 + 150 * EXTRACT(YEAR FROM age(CURRENT_DATE, s.hire_date))
       END,
       601
FROM src_welfare.staff_member s;

-- Staff 2: HR employees move up by 2000 (1-1000 -> 2001-3000, decision 3).
-- employeetype is not copied: it is known from the subclass tables (decision 7)
INSERT INTO staff_member (staff_id, first_name, last_name, phone, hire_date,
                          id_number, base_salary, department_id)
SELECT employeeid + 2000, firstname, lastname, NULL, hiredate,
       id_number, basesalary, departmentid
FROM src_hr.employee;

-- Subclasses
INSERT INTO dorm_manager (staff_id, emergency_phone)
SELECT staff_id, emergency_phone FROM src_welfare.dorm_manager;

INSERT INTO cashier (staff_id, register_number, shift)
SELECT staff_id, register_number, shift FROM src_welfare.cashier;

INSERT INTO administrative_staff (staff_id, office_number, management_level)
SELECT employeeid + 2000, officenumber, managementlevel FROM src_hr.administrativestaff;

INSERT INTO academic_staff (staff_id, research_field, tenure_status)
SELECT employeeid + 2000, researchfield, tenurestatus FROM src_hr.academicstaff;

-- HR activity
INSERT INTO attendance_record (staff_id, record_id, work_date, clock_in_time, clock_out_time)
SELECT employeeid + 2000, recordid, workdate, clockintime, clockouttime
FROM src_hr.attendancerecord;

INSERT INTO employee_training (staff_id, course_id, completion_date)
SELECT employeeid + 2000, courseid, completiondate
FROM src_hr.employee_training;

-- Student Welfare data, as is
INSERT INTO student          SELECT * FROM src_welfare.student;
INSERT INTO building         SELECT * FROM src_welfare.building;
INSERT INTO room             SELECT * FROM src_welfare.room;
INSERT INTO assigned_to      SELECT * FROM src_welfare.assigned_to;
INSERT INTO gym_membership   SELECT * FROM src_welfare.gym_membership;
INSERT INTO tutoring_session SELECT * FROM src_welfare.tutoring_session;
INSERT INTO menu_category    SELECT * FROM src_welfare.menu_category;
INSERT INTO menu_item        SELECT * FROM src_welfare.menu_item;
INSERT INTO meal_purchase    SELECT * FROM src_welfare.meal_purchase;
INSERT INTO includes         SELECT * FROM src_welfare.includes;


-- =====================================================================
-- Part 4 - Check that nothing was lost: every target table has exactly
-- the rows of its source table(s). Any difference cancels the migration.
-- =====================================================================

DO $$
DECLARE
  r RECORD;
  bad TEXT := '';
BEGIN
  FOR r IN
    SELECT * FROM (VALUES
      ('department',           (SELECT COUNT(*) FROM department),
                               (SELECT COUNT(*) FROM src_hr.department) + 1),
      ('training_course',      (SELECT COUNT(*) FROM training_course),
                               (SELECT COUNT(*) FROM src_hr.trainingcourse)),
      ('staff_member',         (SELECT COUNT(*) FROM staff_member),
                               (SELECT COUNT(*) FROM src_welfare.staff_member)
                             + (SELECT COUNT(*) FROM src_hr.employee)),
      ('dorm_manager',         (SELECT COUNT(*) FROM dorm_manager),
                               (SELECT COUNT(*) FROM src_welfare.dorm_manager)),
      ('cashier',              (SELECT COUNT(*) FROM cashier),
                               (SELECT COUNT(*) FROM src_welfare.cashier)),
      ('administrative_staff', (SELECT COUNT(*) FROM administrative_staff),
                               (SELECT COUNT(*) FROM src_hr.administrativestaff)),
      ('academic_staff',       (SELECT COUNT(*) FROM academic_staff),
                               (SELECT COUNT(*) FROM src_hr.academicstaff)),
      ('attendance_record',    (SELECT COUNT(*) FROM attendance_record),
                               (SELECT COUNT(*) FROM src_hr.attendancerecord)),
      ('employee_training',    (SELECT COUNT(*) FROM employee_training),
                               (SELECT COUNT(*) FROM src_hr.employee_training)),
      ('student',              (SELECT COUNT(*) FROM student),
                               (SELECT COUNT(*) FROM src_welfare.student)),
      ('building',             (SELECT COUNT(*) FROM building),
                               (SELECT COUNT(*) FROM src_welfare.building)),
      ('room',                 (SELECT COUNT(*) FROM room),
                               (SELECT COUNT(*) FROM src_welfare.room)),
      ('assigned_to',          (SELECT COUNT(*) FROM assigned_to),
                               (SELECT COUNT(*) FROM src_welfare.assigned_to)),
      ('gym_membership',       (SELECT COUNT(*) FROM gym_membership),
                               (SELECT COUNT(*) FROM src_welfare.gym_membership)),
      ('tutoring_session',     (SELECT COUNT(*) FROM tutoring_session),
                               (SELECT COUNT(*) FROM src_welfare.tutoring_session)),
      ('menu_category',        (SELECT COUNT(*) FROM menu_category),
                               (SELECT COUNT(*) FROM src_welfare.menu_category)),
      ('menu_item',            (SELECT COUNT(*) FROM menu_item),
                               (SELECT COUNT(*) FROM src_welfare.menu_item)),
      ('meal_purchase',        (SELECT COUNT(*) FROM meal_purchase),
                               (SELECT COUNT(*) FROM src_welfare.meal_purchase)),
      ('includes',             (SELECT COUNT(*) FROM includes),
                               (SELECT COUNT(*) FROM src_welfare.includes))
    ) AS t(table_name, migrated, expected)
  LOOP
    IF r.migrated <> r.expected THEN
      bad := bad || format('%s: %s rows instead of %s; ', r.table_name, r.migrated, r.expected);
    END IF;
  END LOOP;
  IF bad <> '' THEN
    RAISE EXCEPTION 'Migration check failed: %', bad;
  END IF;
END $$;


-- =====================================================================
-- Part 5 - Disconnect from the old systems. college_db stands on its own.
-- =====================================================================

DROP SCHEMA src_welfare CASCADE;
DROP SCHEMA src_hr      CASCADE;
DROP SERVER src_welfare_server CASCADE;     -- also drops the user mapping
DROP SERVER src_hr_server      CASCADE;
DROP EXTENSION postgres_fdw;

COMMIT;


-- =====================================================================
-- Checks after the migration
-- =====================================================================

-- Rows in every table
SELECT 'staff_member' AS table_name, COUNT(*) AS row_count FROM staff_member
UNION ALL SELECT 'dorm_manager',         COUNT(*) FROM dorm_manager
UNION ALL SELECT 'cashier',              COUNT(*) FROM cashier
UNION ALL SELECT 'administrative_staff', COUNT(*) FROM administrative_staff
UNION ALL SELECT 'academic_staff',       COUNT(*) FROM academic_staff
UNION ALL SELECT 'department',           COUNT(*) FROM department
UNION ALL SELECT 'training_course',      COUNT(*) FROM training_course
UNION ALL SELECT 'employee_training',    COUNT(*) FROM employee_training
UNION ALL SELECT 'attendance_record',    COUNT(*) FROM attendance_record
UNION ALL SELECT 'student',              COUNT(*) FROM student
UNION ALL SELECT 'building',             COUNT(*) FROM building
UNION ALL SELECT 'room',                 COUNT(*) FROM room
UNION ALL SELECT 'assigned_to',          COUNT(*) FROM assigned_to
UNION ALL SELECT 'gym_membership',       COUNT(*) FROM gym_membership
UNION ALL SELECT 'tutoring_session',     COUNT(*) FROM tutoring_session
UNION ALL SELECT 'menu_category',        COUNT(*) FROM menu_category
UNION ALL SELECT 'menu_item',            COUNT(*) FROM menu_item
UNION ALL SELECT 'meal_purchase',        COUNT(*) FROM meal_purchase
UNION ALL SELECT 'includes',             COUNT(*) FROM includes;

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
FROM staff_member s
LEFT JOIN dorm_manager         dm ON dm.staff_id = s.staff_id
LEFT JOIN cashier              c  ON c.staff_id  = s.staff_id
LEFT JOIN administrative_staff ad ON ad.staff_id = s.staff_id
LEFT JOIN academic_staff       ac ON ac.staff_id = s.staff_id
GROUP BY role
ORDER BY first_id;
