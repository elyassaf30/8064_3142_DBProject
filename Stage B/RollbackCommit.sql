-- =====================================================================
-- Stage B - RollbackCommit.sql
-- =====================================================================

-- ---------------------------------------------------------------------
-- Example 1 - ROLLBACK
-- By mistake, prices of the "American Hot Drinks" category are doubled
-- (instead of +10%). We look at the result and cancel it.
-- Run the lines one by one.
-- ---------------------------------------------------------------------
BEGIN;

UPDATE MENU_ITEM
SET price = price * 2
WHERE category_id = (SELECT category_id FROM MENU_CATEGORY
                     WHERE category_name = 'American Hot Drinks');

SELECT item_name, price
FROM MENU_ITEM
WHERE category_id = (SELECT category_id FROM MENU_CATEGORY
                     WHERE category_name = 'American Hot Drinks')
ORDER BY item_name;

ROLLBACK;

-- After ROLLBACK the prices are back (run the same SELECT again)
SELECT item_name, price
FROM MENU_ITEM
WHERE category_id = (SELECT category_id FROM MENU_CATEGORY
                     WHERE category_name = 'American Hot Drinks')
ORDER BY item_name;


-- ---------------------------------------------------------------------
-- Example 2 - COMMIT
-- Update 2 (5% rent discount for students who tutor) inside a transaction.
-- ---------------------------------------------------------------------

-- Before: assignments that will get the discount
SELECT a.student_id, a.building_id, a.room_number, a.start_date, a.monthly_rent
FROM ASSIGNED_TO a
WHERE (SELECT COALESCE(SUM(t.hours), 0) FROM TUTORING_SESSION t
       WHERE t.tutor_id = a.student_id
         AND t.session_date >= a.start_date
         AND t.session_date <  a.end_date) >= 5
ORDER BY a.student_id, a.start_date;

BEGIN;

UPDATE ASSIGNED_TO a
SET monthly_rent = ROUND(a.monthly_rent * 0.95, 0)
WHERE (SELECT COALESCE(SUM(t.hours), 0) FROM TUTORING_SESSION t
       WHERE t.tutor_id = a.student_id
         AND t.session_date >= a.start_date
         AND t.session_date <  a.end_date) >= 5;

-- (run the "Before" SELECT again: new rents, before COMMIT)

COMMIT;

-- (run the "Before" SELECT again: the new rents stayed after COMMIT)
