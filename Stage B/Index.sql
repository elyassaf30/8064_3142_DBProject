-- =====================================================================
-- Stage B - Index.sql
-- Three indexes. For each: the query time before, CREATE INDEX, the time after.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Index 1 - MEAL_PURCHASE(purchase_date)
-- Used by: main screen, "sales of this month" (dates filter).
-- ---------------------------------------------------------------------
EXPLAIN ANALYZE
SELECT p.payment_method, COUNT(*) AS purchases
FROM MEAL_PURCHASE p
WHERE p.purchase_date BETWEEN DATE '2026-09-01' AND DATE '2026-09-30'
GROUP BY p.payment_method;

CREATE INDEX idx_purchase_date ON MEAL_PURCHASE (purchase_date);

-- (run the same EXPLAIN ANALYZE again)

-- ---------------------------------------------------------------------
-- Index 2 - MEAL_PURCHASE(cashier_id)
-- Used by: dining hall screen, purchases of one cashier.
-- ---------------------------------------------------------------------
EXPLAIN ANALYZE
SELECT p.purchase_id, p.purchase_date, p.payment_method
FROM MEAL_PURCHASE p
WHERE p.cashier_id = 750
ORDER BY p.purchase_date DESC;

CREATE INDEX idx_purchase_cashier ON MEAL_PURCHASE (cashier_id);

-- (run the same EXPLAIN ANALYZE again)

-- ---------------------------------------------------------------------
-- Index 3 - INCLUDES(item_id)
-- The primary key is (purchase_id, item_id), so searching by item alone
-- cannot use it. Used by: dining hall screen, sales of one menu item.
-- ---------------------------------------------------------------------
EXPLAIN ANALYZE
SELECT COUNT(*) AS times_sold, SUM(i.quantity) AS qty_sold
FROM INCLUDES i
WHERE i.item_id = 17;

CREATE INDEX idx_includes_item ON INCLUDES (item_id);

-- (run the same EXPLAIN ANALYZE again)
