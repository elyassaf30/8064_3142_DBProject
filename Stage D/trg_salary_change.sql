-- =====================================================================
--  Stage D - Trigger 1: trg_salary_change  (BEFORE UPDATE OF base_salary)
--
--  Runs on every change of a staff member's salary:
--    * a salary may not go down                      -> exception
--    * a single raise may not be more than 20%       -> exception
--    * every change is written to salary_history, with the reason
--      (the reason comes from the session setting app.raise_reason,
--       which the raise procedure sets; otherwise 'Manual update')
--    * last_raise_date is set to today
-- =====================================================================

CREATE OR REPLACE FUNCTION trg_salary_change_fn()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_change_pct  NUMERIC;
  v_reason      VARCHAR(100);
BEGIN
  -- nothing to do if the salary did not really change
  IF NEW.base_salary = OLD.base_salary THEN
    RETURN NEW;
  END IF;

  IF NEW.base_salary < OLD.base_salary THEN
    RAISE EXCEPTION 'Salary of staff member % cannot go down (% -> %)',
                    OLD.staff_id, OLD.base_salary, NEW.base_salary
      USING ERRCODE = 'check_violation';
  END IF;

  v_change_pct := ROUND((NEW.base_salary - OLD.base_salary) * 100 / OLD.base_salary, 2);

  IF v_change_pct > 20 THEN
    RAISE EXCEPTION 'Raise of % percent for staff member % is above the 20 percent limit',
                    v_change_pct, OLD.staff_id
      USING ERRCODE = 'check_violation';
  END IF;

  v_reason := COALESCE(NULLIF(current_setting('app.raise_reason', true), ''), 'Manual update');

  INSERT INTO salary_history (staff_id, change_date, old_salary, new_salary, reason)
  VALUES (OLD.staff_id, CURRENT_DATE, OLD.base_salary, NEW.base_salary, v_reason);

  NEW.last_raise_date := CURRENT_DATE;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_salary_change ON staff_member;

CREATE TRIGGER trg_salary_change
BEFORE UPDATE OF base_salary ON staff_member
FOR EACH ROW
EXECUTE FUNCTION trg_salary_change_fn();
