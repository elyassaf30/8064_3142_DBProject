-- =====================================================================
--  Stage D - Procedure 1: pr_assign_training
--
--  HR: send every employee of a department who needs training to a course.
--  "Needs training" = never trained, or last course more than p_years before
--  today (the same rule as fn_training_gap_report).
--  For each such employee a row is added to EMPLOYEE_TRAINING with the
--  given completion date.
--
--  The course has a limited number of seats (p_max_seats, default 100:
--  a lecture hall or online course). The employees who waited longest get
--  the seats first: never trained, then the oldest last training, then
--  the earliest hire date. The rest are counted on a waiting list.
--
--  Rules:
--    * employees hired less than 30 days before the course date are still
--      in onboarding and are skipped
--    * the course date can be in the past (registering an old session).
--      If the employee already has this course on this date, the row is
--      skipped (the unique_violation is caught and counted)
--  Prints a summary at the end.
--
--  Exceptions: unknown course, unknown department, course date in the future,
--              number of seats not positive.
-- =====================================================================

-- the old version had 4 parameters; drop it so there is only one procedure
DROP PROCEDURE IF EXISTS pr_assign_training(INT, INT, DATE, INT);

CREATE OR REPLACE PROCEDURE pr_assign_training(p_department_id    INT,
                                               p_course_id        INT,
                                               p_completion_date  DATE DEFAULT CURRENT_DATE,
                                               p_years            INT  DEFAULT 2,
                                               p_max_seats        INT  DEFAULT 100)
LANGUAGE plpgsql
AS $$
DECLARE
  -- explicit cursor: employees of the department who need training
  c_staff CURSOR (p_dep INT, p_cutoff DATE) FOR
    SELECT s.staff_id,
           s.first_name || ' ' || s.last_name AS full_name,
           s.hire_date
    FROM staff_member s
    WHERE s.department_id = p_dep
      AND NOT EXISTS (SELECT 1 FROM employee_training t
                      WHERE t.staff_id = s.staff_id
                        AND t.completion_date >= p_cutoff)
    -- the employees who waited longest get the seats first
    ORDER BY (SELECT MAX(t.completion_date) FROM employee_training t
              WHERE t.staff_id = s.staff_id) NULLS FIRST,
             s.hire_date,
             s.staff_id;

  v_course     training_course%ROWTYPE;   -- record of the course
  v_dept_name  department.department_name%TYPE;
  v_emp        RECORD;
  v_added      INT := 0;
  v_onboarding INT := 0;
  v_duplicate  INT := 0;
  v_waiting    INT := 0;
BEGIN
  IF p_max_seats IS NULL OR p_max_seats <= 0 THEN
    RAISE EXCEPTION 'p_max_seats must be a positive number of seats (got %)', p_max_seats
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  IF p_completion_date > CURRENT_DATE THEN
    RAISE EXCEPTION 'Course date % is in the future', p_completion_date
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  SELECT * INTO v_course FROM training_course WHERE course_id = p_course_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Training course % does not exist', p_course_id
      USING ERRCODE = 'no_data_found';
  END IF;

  SELECT department_name INTO v_dept_name FROM department WHERE department_id = p_department_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Department % does not exist', p_department_id
      USING ERRCODE = 'no_data_found';
  END IF;

  OPEN c_staff(p_department_id, CURRENT_DATE - make_interval(years => p_years));
  LOOP
    FETCH c_staff INTO v_emp;
    EXIT WHEN NOT FOUND;

    IF v_added >= p_max_seats THEN
      v_waiting := v_waiting + 1;                -- the course is full
      CONTINUE;
    END IF;

    IF v_emp.hire_date > p_completion_date - 30 THEN
      v_onboarding := v_onboarding + 1;          -- still in onboarding
      CONTINUE;
    END IF;

    BEGIN
      INSERT INTO employee_training (staff_id, course_id, completion_date)
      VALUES (v_emp.staff_id, p_course_id, p_completion_date);
      v_added := v_added + 1;
    EXCEPTION
      WHEN unique_violation THEN
        v_duplicate := v_duplicate + 1;          -- already has this course on this date
    END;
  END LOOP;
  CLOSE c_staff;

  RAISE NOTICE 'Course "%" (%) on % for department %:',
               v_course.course_name, v_course.provider_name, p_completion_date, v_dept_name;
  RAISE NOTICE '  added: % of % seats, skipped (onboarding): %, skipped (already registered): %',
               v_added, p_max_seats, v_onboarding, v_duplicate;
  RAISE NOTICE '  waiting list (course full): %', v_waiting;
END;
$$;
