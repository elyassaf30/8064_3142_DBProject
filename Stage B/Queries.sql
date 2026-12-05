-- =====================================================================
-- Stage B - Queries.sql
-- Welfare department system (group 8)
--
-- Part 1: 8 SELECT queries, two per screen.
--         Queries 1, 3, 4, 5 are written in two forms (A and B).
--
-- Reference date: some queries ask "who lives in the dorms on a given day".
-- The data covers academic years 2021-2026, so we use 2025-12-01
-- (the middle of the last academic year in the data).
-- =====================================================================


-- =====================================================================
-- SCREEN 1: MAIN SCREEN
-- =====================================================================

-- ---------------------------------------------------------------------
-- Query 1 - Staff summary by role and hiring year
-- For each role (dorm manager / cashier / no role) and each hiring year:
-- how many were hired, their average seniority today, and the role total.
-- ---------------------------------------------------------------------

-- Form A: one pass over STAFF_MEMBER with two LEFT JOINs, then GROUP BY
SELECT CASE
         WHEN dm.staff_id IS NOT NULL THEN 'Dorm manager'
         WHEN c.staff_id  IS NOT NULL THEN 'Cashier'
         ELSE 'No role'
       END                                                  AS role,
       EXTRACT(YEAR FROM s.hire_date)::int                  AS hire_year,
       COUNT(*)                                             AS hired,
       ROUND(AVG((CURRENT_DATE - s.hire_date) / 365.25), 1) AS avg_seniority_years,
       SUM(COUNT(*)) OVER (PARTITION BY
         CASE
           WHEN dm.staff_id IS NOT NULL THEN 'Dorm manager'
           WHEN c.staff_id  IS NOT NULL THEN 'Cashier'
           ELSE 'No role'
         END)                                               AS role_total
FROM STAFF_MEMBER s
LEFT JOIN DORM_MANAGER dm ON dm.staff_id = s.staff_id
LEFT JOIN CASHIER      c  ON c.staff_id  = s.staff_id
GROUP BY 1, 2
ORDER BY role, hire_year;

-- Form B: three separate queries (one per role) joined with UNION ALL
SELECT 'Dorm manager'                                       AS role,
       EXTRACT(YEAR FROM s.hire_date)::int                  AS hire_year,
       COUNT(*)                                             AS hired,
       ROUND(AVG((CURRENT_DATE - s.hire_date) / 365.25), 1) AS avg_seniority_years,
       (SELECT COUNT(*) FROM DORM_MANAGER)                  AS role_total
FROM STAFF_MEMBER s
WHERE s.staff_id IN (SELECT staff_id FROM DORM_MANAGER)
GROUP BY 2
UNION ALL
SELECT 'Cashier',
       EXTRACT(YEAR FROM s.hire_date)::int,
       COUNT(*),
       ROUND(AVG((CURRENT_DATE - s.hire_date) / 365.25), 1),
       (SELECT COUNT(*) FROM CASHIER)
FROM STAFF_MEMBER s
WHERE s.staff_id IN (SELECT staff_id FROM CASHIER)
GROUP BY 2
UNION ALL
SELECT 'No role',
       EXTRACT(YEAR FROM s.hire_date)::int,
       COUNT(*),
       ROUND(AVG((CURRENT_DATE - s.hire_date) / 365.25), 1),
       (SELECT COUNT(*) FROM STAFF_MEMBER x
         WHERE x.staff_id NOT IN (SELECT staff_id FROM DORM_MANAGER)
           AND x.staff_id NOT IN (SELECT staff_id FROM CASHIER))
FROM STAFF_MEMBER s
WHERE s.staff_id NOT IN (SELECT staff_id FROM DORM_MANAGER)
  AND s.staff_id NOT IN (SELECT staff_id FROM CASHIER)
GROUP BY 2
ORDER BY role, hire_year;


-- ---------------------------------------------------------------------
-- Query 2 - Dining hall revenue by year, month and payment method
-- ---------------------------------------------------------------------
SELECT EXTRACT(YEAR  FROM p.purchase_date)::int                    AS year,
       EXTRACT(MONTH FROM p.purchase_date)::int                    AS month,
       p.payment_method,
       COUNT(DISTINCT p.purchase_id)                               AS purchases,
       SUM(i.quantity * m.price)                                   AS revenue,
       ROUND(SUM(i.quantity * m.price) / COUNT(DISTINCT p.purchase_id), 2) AS avg_per_purchase
FROM MEAL_PURCHASE p
JOIN INCLUDES  i ON i.purchase_id = p.purchase_id
JOIN MENU_ITEM m ON m.item_id     = i.item_id
GROUP BY 1, 2, 3
ORDER BY year DESC, month DESC, revenue DESC;


-- =====================================================================
-- SCREEN 2: DORMITORIES
-- =====================================================================

-- ---------------------------------------------------------------------
-- Query 3 - Occupancy of each building on the reference date
-- Building, campus, manager, total beds, residents, occupancy percent.
-- ---------------------------------------------------------------------

-- Form A: compute capacity and residents once per building (subqueries in FROM), then JOIN
SELECT b.building_name,
       b.campus,
       s.first_name || ' ' || s.last_name                               AS manager,
       r.total_beds,
       COALESCE(o.residents, 0)                                         AS residents,
       ROUND(100.0 * COALESCE(o.residents, 0) / r.total_beds, 1)        AS occupancy_pct
FROM BUILDING b
JOIN STAFF_MEMBER s ON s.staff_id = b.manager_id
JOIN (SELECT building_id, SUM(capacity) AS total_beds
      FROM ROOM
      GROUP BY building_id) r ON r.building_id = b.building_id
LEFT JOIN (SELECT building_id, COUNT(*) AS residents
           FROM ASSIGNED_TO
           WHERE DATE '2025-12-01' >= start_date
             AND DATE '2025-12-01' <  end_date
           GROUP BY building_id) o ON o.building_id = b.building_id
ORDER BY occupancy_pct DESC, b.building_name;

-- Form B: correlated subqueries in SELECT (run again for every building)
SELECT b.building_name,
       b.campus,
       (SELECT first_name || ' ' || last_name
          FROM STAFF_MEMBER WHERE staff_id = b.manager_id)              AS manager,
       (SELECT SUM(capacity) FROM ROOM r
         WHERE r.building_id = b.building_id)                           AS total_beds,
       (SELECT COUNT(*) FROM ASSIGNED_TO a
         WHERE a.building_id = b.building_id
           AND DATE '2025-12-01' >= a.start_date
           AND DATE '2025-12-01' <  a.end_date)                         AS residents,
       ROUND(100.0 *
         (SELECT COUNT(*) FROM ASSIGNED_TO a
           WHERE a.building_id = b.building_id
             AND DATE '2025-12-01' >= a.start_date
             AND DATE '2025-12-01' <  a.end_date)
         / (SELECT SUM(capacity) FROM ROOM r
             WHERE r.building_id = b.building_id), 1)                   AS occupancy_pct
FROM BUILDING b
ORDER BY occupancy_pct DESC, b.building_name;


-- ---------------------------------------------------------------------
-- Query 4 - Empty rooms on the reference date
-- Rooms with no active assignment: building, campus, room, floor, capacity.
-- ---------------------------------------------------------------------

-- Form A: NOT EXISTS
SELECT b.building_name,
       b.campus,
       r.room_number,
       r.floor,
       r.capacity
FROM ROOM r
JOIN BUILDING b ON b.building_id = r.building_id
WHERE NOT EXISTS (SELECT 1
                  FROM ASSIGNED_TO a
                  WHERE a.building_id = r.building_id
                    AND a.room_number = r.room_number
                    AND DATE '2025-12-01' >= a.start_date
                    AND DATE '2025-12-01' <  a.end_date)
ORDER BY b.campus, b.building_name, r.room_number;

-- Form B: LEFT JOIN and keep only rooms with no match (IS NULL)
SELECT b.building_name,
       b.campus,
       r.room_number,
       r.floor,
       r.capacity
FROM ROOM r
JOIN BUILDING b ON b.building_id = r.building_id
LEFT JOIN ASSIGNED_TO a
       ON a.building_id = r.building_id
      AND a.room_number = r.room_number
      AND DATE '2025-12-01' >= a.start_date
      AND DATE '2025-12-01' <  a.end_date
WHERE a.student_id IS NULL
ORDER BY b.campus, b.building_name, r.room_number;


-- =====================================================================
-- SCREEN 3: DINING HALL
-- =====================================================================

-- ---------------------------------------------------------------------
-- Query 5 - Menu items that sold more than the average item in their category
-- Category, item, price, quantity sold, category average, revenue.
-- (The category average is over items that were sold at least once.)
-- ---------------------------------------------------------------------

-- Form A: correlated subquery - the category average is recalculated for every item
SELECT c.category_name,
       m.item_name,
       m.price,
       SUM(i.quantity)                                   AS qty_sold,
       ROUND((SELECT AVG(t.q)
              FROM (SELECT SUM(i2.quantity) AS q
                    FROM INCLUDES i2
                    JOIN MENU_ITEM m2 ON m2.item_id = i2.item_id
                    WHERE m2.category_id = c.category_id
                    GROUP BY i2.item_id) t), 1)          AS category_avg,
       SUM(i.quantity * m.price)                         AS revenue
FROM MENU_ITEM m
JOIN MENU_CATEGORY c ON c.category_id = m.category_id
JOIN INCLUDES      i ON i.item_id     = m.item_id
GROUP BY c.category_id, c.category_name, m.item_id, m.item_name, m.price
HAVING SUM(i.quantity) > (SELECT AVG(t.q)
                          FROM (SELECT SUM(i2.quantity) AS q
                                FROM INCLUDES i2
                                JOIN MENU_ITEM m2 ON m2.item_id = i2.item_id
                                WHERE m2.category_id = c.category_id
                                GROUP BY i2.item_id) t)
ORDER BY c.category_name, qty_sold DESC;

-- Form B: compute sales per item and average per category once (WITH), then JOIN
WITH item_sales AS (
  SELECT i.item_id, SUM(i.quantity) AS qty_sold
  FROM INCLUDES i
  GROUP BY i.item_id
),
category_avg AS (
  SELECT m.category_id, AVG(s.qty_sold) AS avg_qty
  FROM item_sales s
  JOIN MENU_ITEM m ON m.item_id = s.item_id
  GROUP BY m.category_id
)
SELECT c.category_name,
       m.item_name,
       m.price,
       s.qty_sold,
       ROUND(ca.avg_qty, 1)        AS category_avg,
       s.qty_sold * m.price        AS revenue
FROM item_sales s
JOIN MENU_ITEM     m  ON m.item_id      = s.item_id
JOIN MENU_CATEGORY c  ON c.category_id  = m.category_id
JOIN category_avg  ca ON ca.category_id = m.category_id
WHERE s.qty_sold > ca.avg_qty
ORDER BY c.category_name, s.qty_sold DESC;


-- ---------------------------------------------------------------------
-- Query 6 - Cashier performance by year
-- Cashier, shift, register, year, purchases, revenue, average purchase.
-- ---------------------------------------------------------------------
SELECT s.first_name || ' ' || s.last_name   AS cashier,
       c.shift,
       c.register_number,
       t.purchase_year,
       COUNT(*)                             AS purchases,
       SUM(t.total)                         AS revenue,
       ROUND(AVG(t.total), 2)               AS avg_purchase
FROM (SELECT p.purchase_id,
             p.cashier_id,
             EXTRACT(YEAR FROM p.purchase_date)::int AS purchase_year,
             SUM(i.quantity * m.price)               AS total
      FROM MEAL_PURCHASE p
      JOIN INCLUDES  i ON i.purchase_id = p.purchase_id
      JOIN MENU_ITEM m ON m.item_id     = i.item_id
      GROUP BY p.purchase_id, p.cashier_id, purchase_year) t
JOIN CASHIER      c ON c.staff_id = t.cashier_id
JOIN STAFF_MEMBER s ON s.staff_id = c.staff_id
GROUP BY s.staff_id, s.first_name, s.last_name, c.shift, c.register_number, t.purchase_year
ORDER BY t.purchase_year DESC, revenue DESC;


-- =====================================================================
-- SCREEN 4: STUDENTS
-- =====================================================================

-- ---------------------------------------------------------------------
-- Query 7 - Student card (search by last name)
-- Details, age, latest dorm assignment, latest gym membership,
-- and number of tutoring sessions as a student and as a tutor.
-- ---------------------------------------------------------------------
SELECT s.student_id,
       s.first_name,
       s.last_name,
       s.email,
       EXTRACT(YEAR FROM age(CURRENT_DATE, s.birth_date))::int  AS age,
       la.building_name                                          AS last_building,
       la.room_number                                            AS last_room,
       la.end_date                                               AS dorm_until,
       lg.end_date                                               AS gym_until,
       (SELECT COUNT(*) FROM TUTORING_SESSION t
         WHERE t.tutee_id = s.student_id)                        AS sessions_as_student,
       (SELECT COUNT(*) FROM TUTORING_SESSION t
         WHERE t.tutor_id = s.student_id)                        AS sessions_as_tutor
FROM STUDENT s
LEFT JOIN LATERAL (SELECT b.building_name, a.room_number, a.end_date
                   FROM ASSIGNED_TO a
                   JOIN BUILDING b ON b.building_id = a.building_id
                   WHERE a.student_id = s.student_id
                   ORDER BY a.start_date DESC
                   LIMIT 1) la ON TRUE
LEFT JOIN LATERAL (SELECT g.end_date
                   FROM GYM_MEMBERSHIP g
                   WHERE g.student_id = s.student_id
                   ORDER BY g.start_date DESC
                   LIMIT 1) lg ON TRUE
WHERE s.last_name ILIKE 'Hoff%'
ORDER BY s.last_name, s.first_name;


-- ---------------------------------------------------------------------
-- Query 8 - Tutors who taught more hours than the average tutor
-- Tutor, sessions, total hours, different students, different courses, last session.
-- ---------------------------------------------------------------------
SELECT s.first_name || ' ' || s.last_name   AS tutor,
       COUNT(*)                             AS sessions,
       SUM(t.hours)                         AS total_hours,
       COUNT(DISTINCT t.tutee_id)           AS students,
       COUNT(DISTINCT t.course_name)        AS courses,
       MAX(t.session_date)                  AS last_session
FROM TUTORING_SESSION t
JOIN STUDENT s ON s.student_id = t.tutor_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING SUM(t.hours) > (SELECT AVG(x.h)
                       FROM (SELECT SUM(hours) AS h
                             FROM TUTORING_SESSION
                             GROUP BY tutor_id) x)
ORDER BY total_hours DESC, tutor;


-- =====================================================================
-- Part 2: UPDATE queries
-- =====================================================================

-- ---------------------------------------------------------------------
-- Update 1 - Menu price revision (dining hall)
-- New price = base price of the dish type * size factor * small variation.
--   Base:   drinks 8, smoothies 14, desserts/pastries/snacks 12,
--           salads/soups/sides/breakfast 18, sandwiches/wraps 22, main dishes 32
--   Size:   Small 0.75, Regular 1, Large 1.3, Family 2.5
--   Variation: +0% / +5% / +10% / +15% by item id, so prices are not all equal.
--   Rounded to a price that ends with .90
-- After the update a small dish is always cheaper than the larger sizes.
-- ---------------------------------------------------------------------

-- Before / after: price range for each dish type
SELECT dish_type,
       COUNT(*)              AS items,
       MIN(price)            AS min_price,
       ROUND(AVG(price), 2)  AS avg_price,
       MAX(price)            AS max_price
FROM (SELECT CASE
               WHEN c.category_name LIKE '%Drinks'    THEN '1 Drinks'
               WHEN c.category_name LIKE '%Smoothies' THEN '2 Smoothies'
               WHEN c.category_name LIKE '%Desserts' OR c.category_name LIKE '%Pastries'
                 OR c.category_name LIKE '%Snacks'    THEN '3 Desserts and snacks'
               WHEN c.category_name LIKE '%Salads' OR c.category_name LIKE '%Soups'
                 OR c.category_name LIKE '%Sides' OR c.category_name LIKE '%Breakfast'
                                                      THEN '4 Salads, soups, sides'
               WHEN c.category_name LIKE '%Sandwiches' OR c.category_name LIKE '%Wraps'
                                                      THEN '5 Sandwiches and wraps'
               ELSE '6 Main dishes'
             END AS dish_type,
             m.price
      FROM MENU_ITEM m
      JOIN MENU_CATEGORY c ON c.category_id = m.category_id) t
GROUP BY dish_type
ORDER BY dish_type;

-- The update
UPDATE MENU_ITEM m
SET price = GREATEST(4.90,
              ROUND(
                (CASE
                   WHEN c.category_name LIKE '%Drinks'    THEN 8
                   WHEN c.category_name LIKE '%Smoothies' THEN 14
                   WHEN c.category_name LIKE '%Desserts' OR c.category_name LIKE '%Pastries'
                     OR c.category_name LIKE '%Snacks'    THEN 12
                   WHEN c.category_name LIKE '%Salads' OR c.category_name LIKE '%Soups'
                     OR c.category_name LIKE '%Sides' OR c.category_name LIKE '%Breakfast' THEN 18
                   WHEN c.category_name LIKE '%Sandwiches' OR c.category_name LIKE '%Wraps' THEN 22
                   ELSE 32
                 END)
                * (CASE
                     WHEN m.item_name LIKE '%(Small)'  THEN 0.75
                     WHEN m.item_name LIKE '%(Large)'  THEN 1.3
                     WHEN m.item_name LIKE '%(Family)' THEN 2.5
                     ELSE 1
                   END)
                * (1 + (m.item_id % 4) * 0.05)
              ) - 0.10)
FROM MENU_CATEGORY c
WHERE c.category_id = m.category_id;

-- ---------------------------------------------------------------------
-- Update 2 - 5% rent discount for students who tutor
-- A student who gave at least 5 hours of tutoring during the period of a
-- dorm assignment gets 5% off the monthly rent of that assignment.
-- (This update is run inside a transaction with COMMIT - see RollbackCommit.sql)
-- ---------------------------------------------------------------------
UPDATE ASSIGNED_TO a
SET monthly_rent = ROUND(a.monthly_rent * 0.95, 0)
WHERE (SELECT COALESCE(SUM(t.hours), 0)
       FROM TUTORING_SESSION t
       WHERE t.tutor_id = a.student_id
         AND t.session_date >= a.start_date
         AND t.session_date <  a.end_date) >= 5;

-- ---------------------------------------------------------------------
-- Update 3 - Convert single rooms to double rooms in busy buildings
-- Buildings with at least 4 residents on the reference date:
-- every single room (capacity 1) becomes a double room (capacity 2).
-- ---------------------------------------------------------------------

-- Before / after: the rooms of the busy buildings
SELECT b.building_name, r.room_number, r.floor, r.capacity
FROM ROOM r
JOIN BUILDING b ON b.building_id = r.building_id
WHERE r.building_id IN (SELECT building_id
                        FROM ASSIGNED_TO
                        WHERE DATE '2025-12-01' >= start_date
                          AND DATE '2025-12-01' <  end_date
                        GROUP BY building_id
                        HAVING COUNT(*) >= 4)
ORDER BY b.building_name, r.room_number;

-- The update
UPDATE ROOM r
SET capacity = 2
WHERE r.capacity = 1
  AND r.building_id IN (SELECT building_id
                        FROM ASSIGNED_TO
                        WHERE DATE '2025-12-01' >= start_date
                          AND DATE '2025-12-01' <  end_date
                        GROUP BY building_id
                        HAVING COUNT(*) >= 4);


-- =====================================================================
-- Part 3: DELETE queries
-- =====================================================================

-- ---------------------------------------------------------------------
-- Delete 1 - Staff members with no role
-- They are neither dorm managers nor cashiers, and no other table points to them.
-- ---------------------------------------------------------------------

-- Before / after
SELECT s.staff_id, s.first_name, s.last_name, s.hire_date
FROM STAFF_MEMBER s
WHERE NOT EXISTS (SELECT 1 FROM DORM_MANAGER d WHERE d.staff_id = s.staff_id)
  AND NOT EXISTS (SELECT 1 FROM CASHIER      c WHERE c.staff_id = s.staff_id)
ORDER BY s.staff_id;

-- The delete
DELETE FROM STAFF_MEMBER s
WHERE NOT EXISTS (SELECT 1 FROM DORM_MANAGER d WHERE d.staff_id = s.staff_id)
  AND NOT EXISTS (SELECT 1 FROM CASHIER      c WHERE c.staff_id = s.staff_id);

-- ---------------------------------------------------------------------
-- Delete 2 - Archive cleanup: gym memberships that ended more than 4 years ago
-- ---------------------------------------------------------------------

-- Before / after: memberships by the year they ended
SELECT EXTRACT(YEAR FROM end_date)::int AS end_year,
       COUNT(*)                         AS memberships
FROM GYM_MEMBERSHIP
GROUP BY end_year
ORDER BY end_year;

-- The delete
DELETE FROM GYM_MEMBERSHIP
WHERE end_date < CURRENT_DATE - INTERVAL '4 years';

-- ---------------------------------------------------------------------
-- Delete 3 - Archive cleanup: dorm assignments that ended more than 4 years ago
-- ---------------------------------------------------------------------

-- Before / after: assignments by the year they ended
SELECT EXTRACT(YEAR FROM end_date)::int AS end_year,
       COUNT(*)                         AS assignments
FROM ASSIGNED_TO
GROUP BY end_year
ORDER BY end_year;

-- The delete
DELETE FROM ASSIGNED_TO
WHERE end_date < CURRENT_DATE - INTERVAL '4 years';


-- =====================================================================
-- Part 4 (extra): data checks and fixes
-- =====================================================================

-- ---------------------------------------------------------------------
-- Check 1 - Purchases recorded before the cashier started working
-- Fix: a "General register" cashier (hired 2000) takes over these purchases.
-- ---------------------------------------------------------------------

-- Check (before / after)
SELECT COUNT(*)                                   AS bad_purchases,
       MIN(p.purchase_date)                       AS first_bad,
       MAX(p.purchase_date)                       AS last_bad,
       COUNT(DISTINCT p.cashier_id)               AS cashiers_involved
FROM MEAL_PURCHASE p
JOIN STAFF_MEMBER s ON s.staff_id = p.cashier_id
WHERE p.purchase_date < s.hire_date;

-- Fix
INSERT INTO STAFF_MEMBER (staff_id, first_name, last_name, phone, hire_date)
VALUES (1201, 'General', 'Register', '0500000000', DATE '2000-01-01');

INSERT INTO CASHIER (staff_id, register_number, shift)
VALUES (1201, 1, 'morning');

UPDATE MEAL_PURCHASE p
SET cashier_id = 1201
FROM STAFF_MEMBER s
WHERE s.staff_id = p.cashier_id
  AND p.purchase_date < s.hire_date;

-- ---------------------------------------------------------------------
-- Check 2 - Dorm assignments of students younger than 16
-- Fix: delete these assignments only. The students stay in the system.
-- ---------------------------------------------------------------------

-- Check (before / after)
SELECT s.student_id, s.first_name, s.last_name, s.birth_date, a.start_date,
       EXTRACT(YEAR FROM age(a.start_date, s.birth_date))::int AS age_at_start
FROM ASSIGNED_TO a
JOIN STUDENT s ON s.student_id = a.student_id
WHERE a.start_date < s.birth_date + INTERVAL '16 years'
ORDER BY age_at_start, s.student_id;

-- Fix
DELETE FROM ASSIGNED_TO a
USING STUDENT s
WHERE s.student_id = a.student_id
  AND a.start_date < s.birth_date + INTERVAL '16 years';
