-- =====================================================================
--  Stage D - Function 2: fn_manager_bonus_pct  (explicit cursor)
--
--  Student Welfare: what raise (in percent) does a dorm manager earn,
--  based on how full their buildings were on a given date?
--
--  The function goes over the buildings the manager runs with an explicit
--  cursor, adds up beds and residents, and turns the occupancy into a raise:
--      occupancy >= 40%  ->  5%
--      occupancy >= 25%  ->  3%
--      occupancy >= 15%  ->  1.5%
--      otherwise         ->  0%
--
--  Exceptions: the staff member is not a dorm manager, or manages no building.
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_manager_bonus_pct(p_staff_id INT,
                                                p_date     DATE DEFAULT CURRENT_DATE)
RETURNS NUMERIC
LANGUAGE plpgsql
AS $$
DECLARE
  -- explicit cursor with a parameter: the manager's buildings on the date
  c_buildings CURSOR (p_manager INT, p_on DATE) FOR
    SELECT b.building_id,
           b.building_name,
           (SELECT SUM(r.capacity) FROM room r
             WHERE r.building_id = b.building_id)                    AS beds,
           (SELECT COUNT(*) FROM assigned_to a
             WHERE a.building_id = b.building_id
               AND p_on >= a.start_date AND p_on < a.end_date)        AS residents
    FROM building b
    WHERE b.manager_id = p_manager;

  v_bld        RECORD;
  v_buildings  INT := 0;
  v_beds       INT := 0;
  v_residents  INT := 0;
  v_occupancy  NUMERIC;
  v_bonus      NUMERIC;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM dorm_manager WHERE staff_id = p_staff_id) THEN
    RAISE EXCEPTION 'Staff member % is not a dorm manager', p_staff_id
      USING ERRCODE = 'no_data_found';
  END IF;

  OPEN c_buildings(p_staff_id, p_date);
  LOOP
    FETCH c_buildings INTO v_bld;
    EXIT WHEN NOT FOUND;

    v_buildings := v_buildings + 1;
    v_beds      := v_beds      + COALESCE(v_bld.beds, 0);
    v_residents := v_residents + v_bld.residents;
  END LOOP;
  CLOSE c_buildings;

  IF v_buildings = 0 OR v_beds = 0 THEN
    RAISE EXCEPTION 'Dorm manager % has no building with beds', p_staff_id
      USING ERRCODE = 'no_data_found';
  END IF;

  v_occupancy := ROUND(100.0 * v_residents / v_beds, 1);

  v_bonus := CASE
               WHEN v_occupancy >= 40 THEN 5
               WHEN v_occupancy >= 25 THEN 3
               WHEN v_occupancy >= 15 THEN 1.5
               ELSE 0
             END;

  RETURN v_bonus;
END;
$$;
