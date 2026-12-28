-- =====================================================================
--  Stage D - Procedure 2: pr_dorm_manager_raises
--
--  Student Welfare + HR: the yearly raise for dorm managers.
--  For every dorm manager (implicit cursor, FOR loop):
--    * a manager who already got a raise this calendar year is skipped
--    * the raise percent comes from fn_manager_bonus_pct (building
--      occupancy on p_date); a manager with 0% gets no raise
--    * otherwise base_salary is updated. The UPDATE fires trg_salary_change,
--      which writes salary_history and sets last_raise_date.
--  Errors of one manager (no building, raise refused by the trigger) are
--  caught, counted and printed, and the procedure moves on to the next one.
--  Prints a summary: raises by percent and the added monthly cost.
--
--  Exception: p_date in the future.
-- =====================================================================

CREATE OR REPLACE PROCEDURE pr_dorm_manager_raises(p_date DATE DEFAULT CURRENT_DATE)
LANGUAGE plpgsql
AS $$
DECLARE
  v_mgr          RECORD;
  v_pct          NUMERIC;
  v_new_salary   NUMERIC(10,2);
  v_raised_5     INT := 0;
  v_raised_3     INT := 0;
  v_raised_15    INT := 0;
  v_no_raise     INT := 0;
  v_this_year    INT := 0;
  v_errors       INT := 0;
  v_added_cost   NUMERIC(12,2) := 0;
BEGIN
  IF p_date > CURRENT_DATE THEN
    RAISE EXCEPTION 'Occupancy date % is in the future', p_date
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  -- the reason the trigger writes to salary_history (only in this transaction)
  PERFORM set_config('app.raise_reason', 'Dorm occupancy raise (' || p_date || ')', true);

  FOR v_mgr IN
    SELECT s.staff_id, s.base_salary, s.last_raise_date
    FROM staff_member s
    JOIN dorm_manager d ON d.staff_id = s.staff_id
    ORDER BY s.staff_id
  LOOP
    -- at most one raise a year
    IF v_mgr.last_raise_date >= date_trunc('year', CURRENT_DATE) THEN
      v_this_year := v_this_year + 1;
      CONTINUE;
    END IF;

    BEGIN
      v_pct := fn_manager_bonus_pct(v_mgr.staff_id, p_date);

      IF v_pct = 0 THEN
        v_no_raise := v_no_raise + 1;
        CONTINUE;
      END IF;

      v_new_salary := ROUND(v_mgr.base_salary * (1 + v_pct / 100), 2);

      UPDATE staff_member
      SET base_salary = v_new_salary
      WHERE staff_id = v_mgr.staff_id;

      v_added_cost := v_added_cost + (v_new_salary - v_mgr.base_salary);

      CASE v_pct
        WHEN 5   THEN v_raised_5  := v_raised_5  + 1;
        WHEN 3   THEN v_raised_3  := v_raised_3  + 1;
        ELSE          v_raised_15 := v_raised_15 + 1;
      END CASE;
    EXCEPTION
      WHEN no_data_found OR check_violation THEN
        v_errors := v_errors + 1;
        RAISE NOTICE '  manager % skipped: %', v_mgr.staff_id, SQLERRM;
    END;
  END LOOP;

  PERFORM set_config('app.raise_reason', '', true);

  RAISE NOTICE 'Dorm manager raises by occupancy on %:', p_date;
  RAISE NOTICE '  5%%: %   3%%: %   1.5%%: %   no raise (low occupancy): %',
               v_raised_5, v_raised_3, v_raised_15, v_no_raise;
  RAISE NOTICE '  already raised this year: %   errors: %', v_this_year, v_errors;
  RAISE NOTICE '  added monthly salary cost: %', v_added_cost;
END;
$$;
