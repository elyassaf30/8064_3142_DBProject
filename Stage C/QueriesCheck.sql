-- =====================================================================
--  Stage C - QueriesCheck.sql
--  Stage B queries that had to change after the integration.
--  All other Stage B queries run on the integrated database as they are.
--
--  The reason: in Stage B a staff member had two possible roles (dorm manager,
--  cashier). After the integration there are four (+ administrative, academic).
--  Code that treats "not a dorm manager and not a cashier" as "no role"
--  now catches the 1,000 HR employees.
-- =====================================================================


-- ---------------------------------------------------------------------
-- Query 1 (Form A) - Staff summary by role and hiring year, four roles
-- ---------------------------------------------------------------------
SELECT CASE
         WHEN dm.staff_id IS NOT NULL THEN 'Dorm manager'
         WHEN c.staff_id  IS NOT NULL THEN 'Cashier'
         WHEN ad.staff_id IS NOT NULL THEN 'Administrative'
         WHEN ac.staff_id IS NOT NULL THEN 'Academic'
         ELSE 'No role'
       END                                                  AS role,
       EXTRACT(YEAR FROM s.hire_date)::int                  AS hire_year,
       COUNT(*)                                             AS hired,
       ROUND(AVG((CURRENT_DATE - s.hire_date) / 365.25), 1) AS avg_seniority_years,
       SUM(COUNT(*)) OVER (PARTITION BY
         CASE
           WHEN dm.staff_id IS NOT NULL THEN 'Dorm manager'
           WHEN c.staff_id  IS NOT NULL THEN 'Cashier'
           WHEN ad.staff_id IS NOT NULL THEN 'Administrative'
           WHEN ac.staff_id IS NOT NULL THEN 'Academic'
           ELSE 'No role'
         END)                                               AS role_total
FROM STAFF_MEMBER s
LEFT JOIN DORM_MANAGER         dm ON dm.staff_id = s.staff_id
LEFT JOIN CASHIER              c  ON c.staff_id  = s.staff_id
LEFT JOIN administrative_staff ad ON ad.staff_id = s.staff_id
LEFT JOIN academic_staff       ac ON ac.staff_id = s.staff_id
GROUP BY 1, 2
ORDER BY role, hire_year;


-- ---------------------------------------------------------------------
-- Delete 1 - Staff members with no role, four roles
-- Stage B form would delete all 1,000 HR employees (and, through
-- ON DELETE CASCADE, their training and attendance records).
-- ---------------------------------------------------------------------

-- Before / after
SELECT COUNT(*) AS staff_without_role
FROM STAFF_MEMBER s
WHERE NOT EXISTS (SELECT 1 FROM DORM_MANAGER         d  WHERE d.staff_id  = s.staff_id)
  AND NOT EXISTS (SELECT 1 FROM CASHIER              c  WHERE c.staff_id  = s.staff_id)
  AND NOT EXISTS (SELECT 1 FROM administrative_staff ad WHERE ad.staff_id = s.staff_id)
  AND NOT EXISTS (SELECT 1 FROM academic_staff       ac WHERE ac.staff_id = s.staff_id);

-- The delete
DELETE FROM STAFF_MEMBER s
WHERE NOT EXISTS (SELECT 1 FROM DORM_MANAGER         d  WHERE d.staff_id  = s.staff_id)
  AND NOT EXISTS (SELECT 1 FROM CASHIER              c  WHERE c.staff_id  = s.staff_id)
  AND NOT EXISTS (SELECT 1 FROM administrative_staff ad WHERE ad.staff_id = s.staff_id)
  AND NOT EXISTS (SELECT 1 FROM academic_staff       ac WHERE ac.staff_id = s.staff_id);
