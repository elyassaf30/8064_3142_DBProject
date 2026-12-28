-- =====================================================================
--  Stage D - AlterTable.sql
--  Table changes made for the Stage D programs (on college_db).
-- =====================================================================

-- 1. The date of the last salary raise of each staff member.
--    The raise procedure uses it to give at most one raise a year.
ALTER TABLE staff_member
  ADD COLUMN last_raise_date DATE;

ALTER TABLE staff_member
  ADD CONSTRAINT chk_staff_last_raise CHECK (last_raise_date IS NULL OR last_raise_date >= hire_date);

-- 2. Salary history: one row for every change of base_salary.
--    Filled only by the trigger trg_salary_change.
CREATE TABLE salary_history
(
  history_id   INT GENERATED ALWAYS AS IDENTITY,
  staff_id     INT            NOT NULL,
  change_date  DATE           NOT NULL DEFAULT CURRENT_DATE,
  old_salary   NUMERIC(10,2)  NOT NULL,
  new_salary   NUMERIC(10,2)  NOT NULL,
  reason       VARCHAR(100)   NOT NULL,
  CONSTRAINT pk_salary_history     PRIMARY KEY (history_id),
  CONSTRAINT fk_history_staff      FOREIGN KEY (staff_id)
      REFERENCES staff_member (staff_id) ON DELETE CASCADE,
  CONSTRAINT chk_history_salaries  CHECK (old_salary > 0 AND new_salary > 0)
);

CREATE INDEX idx_salary_history_staff ON salary_history (staff_id);
