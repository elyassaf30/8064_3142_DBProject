-- =====================================================================
--  Stage D - Main program 2: yearly raise for dorm managers
--
--  Calls:  fn_manager_bonus_pct   (function)
--          pr_dorm_manager_raises (procedure)
--
--  1. Uses the function to compute, for every dorm manager, the raise
--     earned by the occupancy of their building on the reference date
--     (2025-12-01, as in Stage B and C), and prints how many managers
--     earn each raise and the 3 managers with the fullest buildings.
--  2. Runs the procedure, which gives the raises (UPDATE on staff_member,
--     the trigger writes salary_history).
--  3. Prints what was written to salary_history.
-- =====================================================================

DO $$
DECLARE
  c_ref_date CONSTANT DATE := DATE '2025-12-01';

  v_mgr       RECORD;
  v_pct       NUMERIC;
  v_count_5   INT := 0;
  v_count_3   INT := 0;
  v_count_15  INT := 0;
  v_count_0   INT := 0;
  v_hist      RECORD;
BEGIN
  RAISE NOTICE '===== Step 1: raise earned by each dorm manager =====';
  FOR v_mgr IN
    SELECT s.staff_id, s.first_name || ' ' || s.last_name AS full_name, s.base_salary
    FROM staff_member s
    JOIN dorm_manager d ON d.staff_id = s.staff_id
    ORDER BY s.staff_id
  LOOP
    v_pct := fn_manager_bonus_pct(v_mgr.staff_id, c_ref_date);

    IF    v_pct = 5   THEN v_count_5  := v_count_5  + 1;
    ELSIF v_pct = 3   THEN v_count_3  := v_count_3  + 1;
    ELSIF v_pct = 1.5 THEN v_count_15 := v_count_15 + 1;
    ELSE                   v_count_0  := v_count_0  + 1;
    END IF;
  END LOOP;

  RAISE NOTICE '  5%%: %   3%%: %   1.5%%: %   0%%: %',
               v_count_5, v_count_3, v_count_15, v_count_0;

  -- the 3 managers with the fullest buildings, with the raise they get
  FOR v_mgr IN
    SELECT b.manager_id,
           ROUND(100.0 * COUNT(a.student_id)
                 / (SELECT SUM(r.capacity) FROM room r WHERE r.building_id = b.building_id), 1) AS occupancy
    FROM building b
    LEFT JOIN assigned_to a
           ON a.building_id = b.building_id
          AND c_ref_date >= a.start_date AND c_ref_date < a.end_date
    GROUP BY b.building_id, b.manager_id
    ORDER BY occupancy DESC, b.manager_id
    LIMIT 3
  LOOP
    RAISE NOTICE '  manager %: occupancy % percent -> raise % percent',
                 v_mgr.manager_id, v_mgr.occupancy,
                 fn_manager_bonus_pct(v_mgr.manager_id, c_ref_date);
  END LOOP;

  RAISE NOTICE '===== Step 2: give the raises =====';
  CALL pr_dorm_manager_raises(c_ref_date);

  RAISE NOTICE '===== Step 3: salary_history =====';
  SELECT COUNT(*)                        AS changes,
         SUM(new_salary - old_salary)    AS added_cost,
         MIN(new_salary - old_salary)    AS smallest_raise,
         MAX(new_salary - old_salary)    AS largest_raise
  INTO v_hist
  FROM salary_history
  WHERE reason LIKE 'Dorm occupancy raise%';

  RAISE NOTICE '  % rows written, total %, smallest raise %, largest raise %',
               v_hist.changes, v_hist.added_cost, v_hist.smallest_raise, v_hist.largest_raise;
END $$;
