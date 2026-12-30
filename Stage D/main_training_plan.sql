-- =====================================================================
--  Stage D - Main program 1: training plan for the Student Welfare department
--
--  Calls:  fn_training_gap_report (function, returns a ref cursor)
--          pr_assign_training     (procedure)
--
--  1. Gets the ref cursor of employees in department 601 (Student Welfare)
--     who need training, reads it row by row, prints the first 5 and
--     counts them all.
--  2. Sends them to course 203, "Academic Advising & Student
--     Retention Best Practices" (a course that fits dorm and dining staff).
--     The course is held in a lecture hall / online and has 100 seats,
--     so the 100 who waited longest get in and the rest wait for the next one.
--  3. Runs the report again to show how many still need training.
-- =====================================================================

DO $$
DECLARE
  c_main_department CONSTANT INT  := 601;               -- Student Welfare
  c_main_course     CONSTANT INT  := 203;
  c_course_date     CONSTANT DATE := DATE '2026-12-01';
  c_max_seats       CONSTANT INT  := 100;

  v_cur     refcursor;
  v_row     RECORD;
  v_before  INT := 0;
  v_after   INT := 0;
BEGIN
  RAISE NOTICE '===== Step 1: who needs training =====';
  v_cur := fn_training_gap_report(c_main_department, 2);

  LOOP
    FETCH v_cur INTO v_row;
    EXIT WHEN NOT FOUND;
    v_before := v_before + 1;
    IF v_before <= 5 THEN
      RAISE NOTICE '  #% staff % - % (%), last training: %',
                   v_before, v_row.staff_id, v_row.full_name, v_row.staff_type,
                   COALESCE(v_row.last_training_date::TEXT, 'never');
    END IF;
  END LOOP;
  CLOSE v_cur;
  RAISE NOTICE '  ... % employees in the cursor', v_before;

  RAISE NOTICE '===== Step 2: send them to a course =====';
  CALL pr_assign_training(c_main_department, c_main_course, c_course_date, 2, c_max_seats);

  RAISE NOTICE '===== Step 3: the report again =====';
  v_cur := fn_training_gap_report(c_main_department, 2);
  LOOP
    FETCH v_cur INTO v_row;
    EXIT WHEN NOT FOUND;
    v_after := v_after + 1;
  END LOOP;
  CLOSE v_cur;

  RAISE NOTICE 'Employees who need training: before % -> after %', v_before, v_after;
END $$;
