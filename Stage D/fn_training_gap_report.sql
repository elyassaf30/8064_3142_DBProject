-- =====================================================================
--  Stage D - Function 1: fn_training_gap_report  (returns a REF CURSOR)
--
--  HR: which employees of a department need a training course?
--  An employee needs training if they never completed a course, or if
--  their last course was more than p_years years ago.
--
--  Returns a ref cursor over those employees (id, name, staff type,
--  last training date, years since that training), the ones who waited
--  longest first. Before returning, it prints a short summary for the
--  department: how many need training, by staff type.
--
--  Exceptions: unknown department, or p_years not positive.
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_training_gap_report(p_department_id INT,
                                                  p_years         INT DEFAULT 2)
RETURNS refcursor
LANGUAGE plpgsql
AS $$
DECLARE
  v_dept      department%ROWTYPE;     -- record of the department
  v_type      RECORD;                 -- one row of the summary
  v_total     INT := 0;
  v_cutoff    DATE;
  v_result    refcursor := 'training_gap_cursor';
BEGIN
  IF p_years IS NULL OR p_years <= 0 THEN
    RAISE EXCEPTION 'p_years must be a positive number of years (got %)', p_years
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  -- implicit cursor: SELECT INTO a record
  SELECT * INTO v_dept
  FROM department
  WHERE department_id = p_department_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Department % does not exist', p_department_id
      USING ERRCODE = 'no_data_found';
  END IF;

  v_cutoff := CURRENT_DATE - make_interval(years => p_years);

  -- implicit cursor: FOR loop over a query, summary by staff type
  RAISE NOTICE 'Training gap report - department % (%), no training since %',
               v_dept.department_id, v_dept.department_name, v_cutoff;

  FOR v_type IN
    SELECT p.staff_type, COUNT(*) AS employees
    FROM v_employee_profile p
    WHERE p.department_id = p_department_id
      AND (p.last_training_date IS NULL OR p.last_training_date < v_cutoff)
    GROUP BY p.staff_type
    ORDER BY employees DESC
  LOOP
    RAISE NOTICE '  % : % employees need training', v_type.staff_type, v_type.employees;
    v_total := v_total + v_type.employees;
  END LOOP;

  IF v_total = 0 THEN
    RAISE NOTICE '  Everyone in this department is up to date.';
  ELSE
    RAISE NOTICE '  Total: % employees', v_total;
  END IF;

  -- the ref cursor that is returned to the caller
  OPEN v_result FOR
    SELECT p.staff_id,
           p.full_name,
           p.staff_type,
           p.last_training_date,
           CASE
             WHEN p.last_training_date IS NULL THEN NULL
             ELSE EXTRACT(YEAR FROM age(CURRENT_DATE, p.last_training_date))::INT
           END AS years_since_training
    FROM v_employee_profile p
    WHERE p.department_id = p_department_id
      AND (p.last_training_date IS NULL OR p.last_training_date < v_cutoff)
    ORDER BY p.last_training_date NULLS FIRST, p.staff_id;

  RETURN v_result;
END;
$$;
