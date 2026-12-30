<div dir="rtl">

# דוח שלב ד – תכנות

[חזרה לדף הראשי](../README.md)

## תוכן עניינים

1. [הקדמה](#הקדמה)
2. [שינויים בטבלאות](#שינויים-בטבלאות)
3. [התוכניות ואלמנטי התכנות](#התוכניות-ואלמנטי-התכנות)
4. [פונקציה 1 – fn_training_gap_report](#פונקציה-1--fn_training_gap_report)
5. [פונקציה 2 – fn_manager_bonus_pct](#פונקציה-2--fn_manager_bonus_pct)
6. [פרוצדורה 1 – pr_assign_training](#פרוצדורה-1--pr_assign_training)
7. [פרוצדורה 2 – pr_dorm_manager_raises](#פרוצדורה-2--pr_dorm_manager_raises)
8. [טריגר 1 – trg_salary_change](#טריגר-1--trg_salary_change)
9. [טריגר 2 – trg_room_capacity](#טריגר-2--trg_room_capacity)
10. [תוכנית ראשית 1 – תוכנית השתלמויות](#תוכנית-ראשית-1--תוכנית-השתלמויות)
11. [תוכנית ראשית 2 – העלאות לאחראי מעונות](#תוכנית-ראשית-2--העלאות-לאחראי-מעונות)
12. [גיבוי](#גיבוי)
13. [קבצי השלב](#קבצי-השלב)

## הקדמה

בשלב הזה כתבנו תוכניות PL/pgSQL על המסד המשולב משלב ג (`college_db`, המערכת שנוצרה ב-migration של אגף רווחת הסטודנט ואגף משאבי אנוש). התוכניות משתמשות בטבלאות של שני האגפים.

| סוג | תוכנית | האגף | מה היא עושה |
|---:|---:|---:|---:|
| פונקציה | `fn_training_gap_report` | משאבי אנוש | מחזירה Ref Cursor של העובדים במחלקה שצריכים השתלמות |
| פונקציה | `fn_manager_bonus_pct` | רווחת הסטודנט | מחשבת את אחוז ההעלאה של אחראי מעונות לפי התפוסה בבניין שלו |
| פרוצדורה | `pr_assign_training` | משאבי אנוש | רושמת להשתלמות את העובדים במחלקה שצריכים אותה, לפי מספר המקומות בקורס |
| פרוצדורה | `pr_dorm_manager_raises` | שני האגפים | נותנת את ההעלאה השנתית לכל אחראי המעונות |
| טריגר (UPDATE) | `trg_salary_change` | משאבי אנוש | בודק כל שינוי שכר ורושם אותו בהיסטוריית השכר |
| טריגר (INSERT, UPDATE) | `trg_room_capacity` | רווחת הסטודנט | לא מאפשר לשבץ סטודנט לחדר מלא |
| תוכנית ראשית | `main_training_plan` | משאבי אנוש | `fn_training_gap_report` + `pr_assign_training` |
| תוכנית ראשית | `main_dorm_raises` | שני האגפים | `fn_manager_bonus_pct` + `pr_dorm_manager_raises` |

**סדר ההרצה:** [AlterTable.sql](AlterTable.sql) ← שני הטריגרים ← שתי הפונקציות ← שתי הפרוצדורות ← שתי התוכניות הראשיות ← [Tests.sql](Tests.sql). כל הפלטים בדוח הם מהרצה אחת כזו, מההתחלה, על עותק נקי של המסד משלב ג.

**הוכחת הריצה:** לכל תוכנית מופיע הפלט שלה, השינוי במסד הנתונים (לפני ואחרי), וכל חריגה שהיא זורקת: גם כטקסט וגם כצילום מסך מ-pgAdmin. את ההרצות של כל תוכנית לבד ואת החריגות כתבנו בקובץ [Tests.sql](Tests.sql). את הצילומים צילמנו על מסד נקי (העתק של המסד משלב ג עם התוכניות מותקנות), כשהרצנו קודם את שתי התוכניות הראשיות ואחר כך את Tests.sql לפי הסדר.

## שינויים בטבלאות

כל השינויים נמצאים ב-[AlterTable.sql](AlterTable.sql):

| שינוי | פקודה | למה |
|---:|---:|---:|
| עמודה חדשה `last_raise_date` ב-`staff_member` | `ALTER TABLE ... ADD COLUMN` | פרוצדורת ההעלאות נותנת לכל עובד העלאה אחת בשנה לכל היותר, ולכן צריך לדעת מתי הייתה ההעלאה האחרונה |
| אילוץ `chk_staff_last_raise` | `ALTER TABLE ... ADD CONSTRAINT` | תאריך ההעלאה לא יכול להיות לפני תאריך הקליטה |
| טבלה חדשה `salary_history` | `CREATE TABLE` | היסטוריית שכר: שורה לכל שינוי שכר, עם השכר הקודם, השכר החדש והסיבה. רק הטריגר `trg_salary_change` כותב אליה |

</div>

```sql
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
```

<div dir="rtl">

## התוכניות ואלמנטי התכנות

| תוכנית | Cursor מרומז | Cursor מפורש | Ref Cursor | DML | הסתעפויות | לולאות | Exception | רשומות |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `fn_training_gap_report` | ✓ | | ✓ (מחזירה) | | ✓ | ✓ | ✓ זורקת | ✓ |
| `fn_manager_bonus_pct` | | ✓ | | | ✓ | ✓ | ✓ זורקת | ✓ |
| `pr_assign_training` | ✓ | ✓ | | ✓ INSERT | ✓ | ✓ | ✓ זורקת ותופסת | ✓ |
| `pr_dorm_manager_raises` | ✓ | | | ✓ UPDATE | ✓ | ✓ | ✓ זורקת ותופסת | ✓ |
| `trg_salary_change` | | | | ✓ INSERT | ✓ | | ✓ זורק | ✓ (OLD, NEW) |
| `trg_room_capacity` | ✓ | | | | ✓ | | ✓ זורק | ✓ |
| `main_training_plan` | | | ✓ (קוראת) | ✓ (דרך הפרוצדורה) | ✓ | ✓ | | ✓ |
| `main_dorm_raises` | ✓ | | | ✓ (דרך הפרוצדורה) | ✓ | ✓ | | ✓ |

**מה כל אלמנט אומר אצלנו:**
- **Cursor מרומז:** `SELECT ... INTO` ו-`FOR rec IN SELECT ... LOOP`, שבהם PostgreSQL פותח וסוגר את ה-cursor לבד.
- **Cursor מפורש:** `CURSOR ... FOR` עם פרמטרים, ו-`OPEN`, `FETCH` ו-`CLOSE` שאנחנו כותבים בעצמנו.
- **Ref Cursor:** פונקציה שמחזירה `refcursor`, ותוכנית ראשית שקוראת ממנו עם `FETCH`.
- **רשומות:** `%ROWTYPE`, `%TYPE`, `RECORD`, ובטריגרים גם `OLD` ו-`NEW`.

## פונקציה 1 – fn_training_gap_report

**תיאור:** משאבי אנוש רוצים לדעת אילו עובדים במחלקה צריכים השתלמות: עובדים שלא עשו אף השתלמות, או שההשתלמות האחרונה שלהם הייתה לפני יותר מ-`p_years` שנים. הפונקציה:
1. בודקת את הפרמטרים. אם מספר השנים לא חיובי או שהמחלקה לא קיימת, היא זורקת חריגה.
2. קוראת את פרטי המחלקה לרשומה מסוג `department%ROWTYPE`, עם `SELECT INTO` (cursor מרומז).
3. מדפיסה סיכום לפי סוג עובד, עם לולאת `FOR` על שאילתה (cursor מרומז).
4. פותחת **Ref Cursor** על רשימת העובדים, ממוינת כך שמי שמחכה הכי הרבה זמן מופיע ראשון, ומחזירה אותו.

</div>

```sql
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
```

<div dir="rtl">

**הוכחה – הפונקציה מחזירה cursor, וקוראים ממנו** (מחלקה 107, Finance & Accounting):

</div>

```
BEGIN;
SELECT fn_training_gap_report(107, 2);
NOTICE:  Training gap report - department 107 (Finance & Accounting), no training since 2024-12-28
NOTICE:    Academic : 1 employees need training
NOTICE:    Administrative : 1 employees need training
NOTICE:    Total: 2 employees
 fn_training_gap_report
------------------------
 training_gap_cursor
(1 row)

FETCH ALL FROM training_gap_cursor;
 staff_id |    full_name     |   staff_type   | last_training_date | years_since_training
----------+------------------+----------------+--------------------+----------------------
     2507 | Employee Test507 | Administrative |                    |
     2989 | Employee Test989 | Academic       |                    |
(2 rows)

COMMIT;
```

<div dir="rtl">

**צילום המסך מ-pgAdmin:**

<img src="screens/fn1_cursor.png" alt="fn1_cursor" width="750">

**הוכחה – חריגות:**

</div>

```
SELECT fn_training_gap_report(9999, 2);
ERROR:  Department 9999 does not exist

SELECT fn_training_gap_report(107, 0);
ERROR:  p_years must be a positive number of years (got 0)
```

<div dir="rtl">

**צילום המסך מ-pgAdmin:**

<img src="screens/fn1_error.png" alt="fn1_error" width="750">

## פונקציה 2 – fn_manager_bonus_pct

**תיאור:** כמה אחוזי העלאה מגיעים לאחראי מעונות, לפי התפוסה בבניינים שלו בתאריך נתון. הפונקציה:
1. בודקת שהעובד הוא אחראי מעונות. אם לא, היא זורקת חריגה.
2. עוברת עם **cursor מפורש עם פרמטרים** (`OPEN`, `FETCH` ו-`CLOSE` בלולאה) על הבניינים שהוא אחראי עליהם, וסוכמת מיטות ודיירים.
3. אם אין לו בניין עם מיטות, היא זורקת חריגה.
4. מחשבת את אחוז התפוסה וממירה אותו לאחוז העלאה עם `CASE`:

| תפוסה | העלאה |
|---:|---:|
| 40% ומעלה | 5% |
| 25% עד 40% | 3% |
| 15% עד 25% | 1.5% |
| פחות מ-15% | 0% |

</div>

```sql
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
```

<div dir="rtl">

**הוכחה – אחוז ההעלאה של כמה אחראי מעונות** (תפוסה ב-1.12.2025, ארבע הדרגות):

</div>

```
 staff_id |    manager    | raise_pct
----------+---------------+-----------
       38 | Talia Eliyahu |         5
        1 | Eliya Weiss   |         3
        4 | Hodaya Paz    |       1.5
        3 | Yaara Biton   |         0
(4 rows)
```

<div dir="rtl">

**צילום המסך מ-pgAdmin:**

<img src="screens/fn2_result.png" alt="fn2_result" width="750">

**הוכחה – חריגה** (עובד 2001 הוא עובד מנהלי, לא אחראי מעונות):

</div>

```
SELECT fn_manager_bonus_pct(2001, DATE '2025-12-01');
ERROR:  Staff member 2001 is not a dorm manager
```

<div dir="rtl">

**צילום המסך מ-pgAdmin:**

<img src="screens/fn2_error.png" alt="fn2_error" width="750">

## פרוצדורה 1 – pr_assign_training

**תיאור:** רושמת להשתלמות את העובדים במחלקה שצריכים השתלמות, לפי אותו כלל כמו בפונקציה 1: אין השתלמות ב-`p_years` השנים האחרונות. לכל עובד כזה נוספת שורה ל-`employee_training` (**INSERT**). הפרוצדורה:
1. בודקת שתאריך הקורס לא בעתיד, ושהקורס והמחלקה קיימים. כל אחד מהם נקרא עם `SELECT INTO`, הקורס לרשומה מסוג `training_course%ROWTYPE`. אם משהו לא תקין, היא זורקת חריגה.
2. עוברת על העובדים עם **cursor מפורש עם פרמטרים**. הסדר: קודם מי שמחכה הכי הרבה זמן (בלי השתלמות בכלל, אחר כך ההשתלמות האחרונה הכי ישנה, ואחר כך הוותק).
3. לקורס יש מספר מקומות (`p_max_seats`, ברירת מחדל 100). כשהקורס מתמלא, שאר העובדים **נספרים ברשימת המתנה** לקורס הבא. מספר מקומות לא חיובי זורק חריגה.
4. **מדלגת** על עובד שהתקבל פחות מ-30 יום לפני הקורס, כי הוא עדיין בקליטה.
5. מוסיפה את השורה בתוך בלוק `BEGIN ... EXCEPTION`. אפשר לרשום גם קורס שהתקיים בעבר, ואם העובד כבר רשום לאותו קורס באותו תאריך, החריגה `unique_violation` **נתפסת ונספרת**, והפרוצדורה ממשיכה לעובד הבא.
6. מדפיסה סיכום: כמה נוספו מתוך מספר המקומות, כמה דולגו בגלל קליטה, כמה כבר היו רשומים, וכמה ברשימת ההמתנה.

</div>

```sql
-- =====================================================================
--  Stage D - Procedure 1: pr_assign_training
--
--  HR: send every employee of a department who needs training to a course.
--  "Needs training" = never trained, or last course more than p_years before
--  today (the same rule as fn_training_gap_report).
--  For each such employee a row is added to EMPLOYEE_TRAINING with the
--  given completion date.
--
--  The course has a limited number of seats (p_max_seats, default 100:
--  a lecture hall or online course). The employees who waited longest get
--  the seats first: never trained, then the oldest last training, then
--  the earliest hire date. The rest are counted on a waiting list.
--
--  Rules:
--    * employees hired less than 30 days before the course date are still
--      in onboarding and are skipped
--    * the course date can be in the past (registering an old session).
--      If the employee already has this course on this date, the row is
--      skipped (the unique_violation is caught and counted)
--  Prints a summary at the end.
--
--  Exceptions: unknown course, unknown department, course date in the future,
--              number of seats not positive.
-- =====================================================================

-- the old version had 4 parameters; drop it so there is only one procedure
DROP PROCEDURE IF EXISTS pr_assign_training(INT, INT, DATE, INT);

CREATE OR REPLACE PROCEDURE pr_assign_training(p_department_id    INT,
                                               p_course_id        INT,
                                               p_completion_date  DATE DEFAULT CURRENT_DATE,
                                               p_years            INT  DEFAULT 2,
                                               p_max_seats        INT  DEFAULT 100)
LANGUAGE plpgsql
AS $$
DECLARE
  -- explicit cursor: employees of the department who need training
  c_staff CURSOR (p_dep INT, p_cutoff DATE) FOR
    SELECT s.staff_id,
           s.first_name || ' ' || s.last_name AS full_name,
           s.hire_date
    FROM staff_member s
    WHERE s.department_id = p_dep
      AND NOT EXISTS (SELECT 1 FROM employee_training t
                      WHERE t.staff_id = s.staff_id
                        AND t.completion_date >= p_cutoff)
    -- the employees who waited longest get the seats first
    ORDER BY (SELECT MAX(t.completion_date) FROM employee_training t
              WHERE t.staff_id = s.staff_id) NULLS FIRST,
             s.hire_date,
             s.staff_id;

  v_course     training_course%ROWTYPE;   -- record of the course
  v_dept_name  department.department_name%TYPE;
  v_emp        RECORD;
  v_added      INT := 0;
  v_onboarding INT := 0;
  v_duplicate  INT := 0;
  v_waiting    INT := 0;
BEGIN
  IF p_max_seats IS NULL OR p_max_seats <= 0 THEN
    RAISE EXCEPTION 'p_max_seats must be a positive number of seats (got %)', p_max_seats
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  IF p_completion_date > CURRENT_DATE THEN
    RAISE EXCEPTION 'Course date % is in the future', p_completion_date
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  SELECT * INTO v_course FROM training_course WHERE course_id = p_course_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Training course % does not exist', p_course_id
      USING ERRCODE = 'no_data_found';
  END IF;

  SELECT department_name INTO v_dept_name FROM department WHERE department_id = p_department_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Department % does not exist', p_department_id
      USING ERRCODE = 'no_data_found';
  END IF;

  OPEN c_staff(p_department_id, CURRENT_DATE - make_interval(years => p_years));
  LOOP
    FETCH c_staff INTO v_emp;
    EXIT WHEN NOT FOUND;

    IF v_added >= p_max_seats THEN
      v_waiting := v_waiting + 1;                -- the course is full
      CONTINUE;
    END IF;

    IF v_emp.hire_date > p_completion_date - 30 THEN
      v_onboarding := v_onboarding + 1;          -- still in onboarding
      CONTINUE;
    END IF;

    BEGIN
      INSERT INTO employee_training (staff_id, course_id, completion_date)
      VALUES (v_emp.staff_id, p_course_id, p_completion_date);
      v_added := v_added + 1;
    EXCEPTION
      WHEN unique_violation THEN
        v_duplicate := v_duplicate + 1;          -- already has this course on this date
    END;
  END LOOP;
  CLOSE c_staff;

  RAISE NOTICE 'Course "%" (%) on % for department %:',
               v_course.course_name, v_course.provider_name, p_completion_date, v_dept_name;
  RAISE NOTICE '  added: % of % seats, skipped (onboarding): %, skipped (already registered): %',
               v_added, p_max_seats, v_onboarding, v_duplicate;
  RAISE NOTICE '  waiting list (course full): %', v_waiting;
END;
$$;
```

<div dir="rtl">

**הוכחה – המסד מתעדכן.** רישום של קורס שהתקיים ב-15.3.2023 לעובדי מחלקה 107. לפני ההרצה אין אף שורה, ואחריה יש שתיים:

</div>

```
 rows_before
-------------
           0

CALL pr_assign_training(107, 201, DATE '2023-03-15');
NOTICE:  Course "Pedagogical Innovation & Active Teaching Methods" (Center for Teaching Excellence) on 2023-03-15 for department Finance & Accounting:
NOTICE:    added: 2 of 100 seats, skipped (onboarding): 0, skipped (already registered): 0
NOTICE:    waiting list (course full): 0
CALL

 staff_id |     employee     | course_id | completion_date
----------+------------------+-----------+-----------------
     2507 | Employee Test507 |       201 | 2023-03-15
     2989 | Employee Test989 |       201 | 2023-03-15
(2 rows)
```

<div dir="rtl">

**צילומי המסך מ-pgAdmin:**

<img src="screens/pr1_run.png" alt="pr1_run" width="750">

<img src="screens/pr1_after.png" alt="pr1_after" width="750">

**הוכחה – החריגה נתפסת.** אותה קריאה שוב. השורות כבר קיימות, ולכן ה-`unique_violation` נתפס ונספר, והפרוצדורה מסתיימת בלי שגיאה:

</div>

```
CALL pr_assign_training(107, 201, DATE '2023-03-15');
NOTICE:  Course "Pedagogical Innovation & Active Teaching Methods" (Center for Teaching Excellence) on 2023-03-15 for department Finance & Accounting:
NOTICE:    added: 0 of 100 seats, skipped (onboarding): 0, skipped (already registered): 2
NOTICE:    waiting list (course full): 0
CALL
```

<div dir="rtl">

**צילום המסך מ-pgAdmin:**

<img src="screens/pr1_duplicate.png" alt="pr1_duplicate" width="750">

**הוכחה – חריגות שנזרקות:**

</div>

```
CALL pr_assign_training(107, 9999);
ERROR:  Training course 9999 does not exist

CALL pr_assign_training(107, 201, CURRENT_DATE + 1);
ERROR:  Course date 2026-12-29 is in the future
```

<div dir="rtl">

**צילום המסך מ-pgAdmin:**

<img src="screens/pr1_error.png" alt="pr1_error" width="750">

## פרוצדורה 2 – pr_dorm_manager_raises

**תיאור:** ההעלאה השנתית של אחראי המעונות. הפרוצדורה עוברת על כל אחראי המעונות בלולאת `FOR` (cursor מרומז), ולכל אחד:
1. **מדלגת** עליו אם כבר קיבל העלאה בשנה הנוכחית (לפי `last_raise_date`).
2. מחשבת את אחוז ההעלאה עם **הפונקציה `fn_manager_bonus_pct`**. אם יצא 0%, אין העלאה.
3. מעדכנת את השכר (**UPDATE**). העדכון מפעיל את הטריגר `trg_salary_change`, שרושם את השינוי ב-`salary_history` ומעדכן את `last_raise_date`.
4. כל שגיאה של אחראי אחד **נתפסת** (`no_data_found` מהפונקציה, או `check_violation` מהטריגר), מודפסת ונספרת, והפרוצדורה ממשיכה לאחראי הבא.

את הסיבה שתיכתב בהיסטוריית השכר הפרוצדורה מעבירה לטריגר עם `set_config`, רק לטרנזקציה הנוכחית. בסוף היא מדפיסה כמה קיבלו כל אחוז, ואת התוספת לעלות השכר החודשית.

</div>

```sql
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
```

<div dir="rtl">

**הוכחה – ההרצה הראשונה** (מתוך תוכנית ראשית 2): 290 אחראי מעונות קיבלו העלאה, ו-210 לא קיבלו כי התפוסה אצלם נמוכה:

</div>

```
NOTICE:  Dorm manager raises by occupancy on 2025-12-01:
NOTICE:    5%: 15   3%: 106   1.5%: 169   no raise (low occupancy): 210
NOTICE:    already raised this year: 0   errors: 0
NOTICE:    added monthly salary cost: 103266.25
```

<div dir="rtl">

**הוכחה – המסד התעדכן.** השכר החדש, תאריך ההעלאה ושורת ההיסטוריה של שלושה אחראים. ההעלאות הן 3%, 1.5% ו-5%:

</div>

```
 staff_id | base_salary | last_raise_date | old_salary | new_salary |              reason
----------+-------------+-----------------+------------+------------+-----------------------------------
        1 |    19827.50 | 2026-12-28      |   19250.00 |   19827.50 | Dorm occupancy raise (2025-12-01)
        4 |    15478.75 | 2026-12-28      |   15250.00 |   15478.75 | Dorm occupancy raise (2025-12-01)
       38 |    15225.00 | 2026-12-28      |   14500.00 |   15225.00 | Dorm occupancy raise (2025-12-01)
(3 rows)
```

<div dir="rtl">

**צילום המסך מ-pgAdmin:**

<img src="screens/pr2_after.png" alt="pr2_after" width="750">

**הוכחה – הסתעפות "כבר קיבל העלאה השנה".** הרצה שנייה באותה שנה: כל 290 האחראים שכבר קיבלו העלאה מדולגים, ואף שכר לא משתנה:

</div>

```
CALL pr_dorm_manager_raises(DATE '2025-12-01');
NOTICE:  Dorm manager raises by occupancy on 2025-12-01:
NOTICE:    5%: 0   3%: 0   1.5%: 0   no raise (low occupancy): 210
NOTICE:    already raised this year: 290   errors: 0
NOTICE:    added monthly salary cost: 0.00
CALL
```

<div dir="rtl">

**צילום המסך מ-pgAdmin:**

<img src="screens/pr2_rerun.png" alt="pr2_rerun" width="750">

**הוכחה – חריגה:**

</div>

```
CALL pr_dorm_manager_raises(CURRENT_DATE + 7);
ERROR:  Occupancy date 2027-01-04 is in the future
```

<div dir="rtl">

**צילום המסך מ-pgAdmin:**

<img src="screens/pr2_error.png" alt="pr2_error" width="750">

## טריגר 1 – trg_salary_change

**תיאור:** טריגר `BEFORE UPDATE OF base_salary` על `staff_member`. הוא רץ בכל שינוי שכר, לכל עובד:
- **שכר לא יכול לרדת:** אם השכר החדש נמוך מהקודם, הטריגר זורק חריגה.
- **העלאה אחת לא יכולה להיות יותר מ-20%:** אם כן, הטריגר זורק חריגה.
- **כל שינוי שעובר נרשם ב-`salary_history`** (INSERT) עם השכר הקודם, השכר החדש והסיבה. אם הסיבה לא הוגדרה, נרשם `Manual update`.
- **`last_raise_date` מתעדכן** לתאריך של היום.

</div>

```sql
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
```

<div dir="rtl">

**הוכחה** (עובד 2001): ירידה בשכר והעלאה של 25% נחסמות, והעלאה של 4% עוברת ונרשמת בהיסטוריה:

</div>

```
 staff_id | base_salary | last_raise_date
----------+-------------+-----------------
     2001 |    39267.15 |
(1 row)

UPDATE staff_member SET base_salary = base_salary - 100 WHERE staff_id = 2001;
ERROR:  Salary of staff member 2001 cannot go down (39267.15 -> 39167.15)

UPDATE staff_member SET base_salary = ROUND(base_salary * 1.25, 2) WHERE staff_id = 2001;
ERROR:  Raise of 25.00 percent for staff member 2001 is above the 20 percent limit

UPDATE staff_member SET base_salary = ROUND(base_salary * 1.04, 2) WHERE staff_id = 2001;
UPDATE 1

 staff_id | base_salary | last_raise_date
----------+-------------+-----------------
     2001 |    40837.84 | 2026-12-28
(1 row)

 history_id | staff_id | change_date | old_salary | new_salary |    reason
------------+----------+-------------+------------+------------+---------------
        291 |     2001 | 2026-12-28  |   39267.15 |   40837.84 | Manual update
(1 row)
```

<div dir="rtl">

**צילומי המסך מ-pgAdmin:**

<img src="screens/trg1_down.png" alt="trg1_down" width="750">

<img src="screens/trg1_over20.png" alt="trg1_over20" width="750">

<img src="screens/trg1_ok.png" alt="trg1_ok" width="750">

## טריגר 2 – trg_room_capacity

**תיאור:** טריגר `BEFORE INSERT OR UPDATE` על `assigned_to`, שלא מאפשר לשבץ בחדר יותר סטודנטים ממספר המיטות שבו. הטריגר:
1. קורא את החדר לרשומה מסוג `room%ROWTYPE`. אם החדר לא קיים, הוא זורק חריגה.
2. סופר כמה סטודנטים אחרים גרים באותו חדר בתקופה שחופפת לתאריכים החדשים.
3. אם החדר כבר מלא בתקופה הזו, הוא זורק חריגה.

הטריגר עובד גם על **UPDATE** (העברת סטודנט לחדר אחר, או שינוי תאריכים). במקרה כזה השורה שמשתנה לא נספרת נגד עצמה.

</div>

```sql
-- =====================================================================
--  Stage D - Trigger 2: trg_room_capacity  (BEFORE INSERT OR UPDATE on ASSIGNED_TO)
--
--  A room cannot hold more students than its capacity.
--  When a student is assigned to a room (or an assignment is moved or
--  extended), the trigger counts the other students whose stay in the
--  same room overlaps the new dates. If the room is already full during
--  that period, the assignment is refused.
-- =====================================================================

CREATE OR REPLACE FUNCTION trg_room_capacity_fn()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_room      room%ROWTYPE;      -- record of the room
  v_occupied  INT;
BEGIN
  SELECT * INTO v_room
  FROM room
  WHERE building_id = NEW.building_id
    AND room_number = NEW.room_number;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Room % in building % does not exist',
                    NEW.room_number, NEW.building_id
      USING ERRCODE = 'foreign_key_violation';
  END IF;

  -- other students in the same room during an overlapping period
  SELECT COUNT(*) INTO v_occupied
  FROM assigned_to a
  WHERE a.building_id = NEW.building_id
    AND a.room_number = NEW.room_number
    AND daterange(a.start_date, a.end_date) && daterange(NEW.start_date, NEW.end_date)
    -- on UPDATE, the row being changed is not counted against itself
    AND (TG_OP = 'INSERT'
         OR NOT (a.student_id  = OLD.student_id
             AND a.building_id = OLD.building_id
             AND a.room_number = OLD.room_number
             AND a.start_date  = OLD.start_date));

  IF v_occupied >= v_room.capacity THEN
    RAISE EXCEPTION 'Room % in building % is full: % of % beds taken between % and %',
                    NEW.room_number, NEW.building_id, v_occupied, v_room.capacity,
                    NEW.start_date, NEW.end_date
      USING ERRCODE = 'check_violation';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_room_capacity ON assigned_to;

CREATE TRIGGER trg_room_capacity
BEFORE INSERT OR UPDATE OF building_id, room_number, start_date, end_date ON assigned_to
FOR EACH ROW
EXECUTE FUNCTION trg_room_capacity_fn();
```

<div dir="rtl">

**הוכחה** (בניין 2, שנת 2025/26). בחדר 2 יש מיטה אחת והיא תפוסה. בחדר 201 יש 3 מיטות, ואחת מהן תפוסה:

</div>

```
-- room 2 is full
INSERT INTO assigned_to (student_id, building_id, room_number, start_date, end_date, monthly_rent)
VALUES (100003, 2, 2, DATE '2025-10-01', DATE '2026-07-31', 2200);
ERROR:  Room 2 in building 2 is full: 1 of 1 beds taken between 2025-10-01 and 2026-07-31

-- room 201 has free beds
INSERT INTO assigned_to (student_id, building_id, room_number, start_date, end_date, monthly_rent)
VALUES (100003, 2, 201, DATE '2025-10-01', DATE '2026-07-31', 2200);
INSERT 0 1

 student_id | building_id | room_number | start_date |  end_date  | monthly_rent
------------+-------------+-------------+------------+------------+--------------
     100003 |           2 |         201 | 2025-10-01 | 2026-07-31 |      2200.00
(1 row)

-- UPDATE: moving the student to room 202 (1 bed, taken)
UPDATE assigned_to SET room_number = 202
WHERE student_id = 100003 AND building_id = 2 AND room_number = 201 AND start_date = DATE '2025-10-01';
ERROR:  Room 202 in building 2 is full: 1 of 1 beds taken between 2025-10-01 and 2026-07-31
```

<div dir="rtl">

**צילומי המסך מ-pgAdmin:**

<img src="screens/trg2_full.png" alt="trg2_full" width="750">

<img src="screens/trg2_ok.png" alt="trg2_ok" width="750">

<img src="screens/trg2_update.png" alt="trg2_update" width="750">

## תוכנית ראשית 1 – תוכנית השתלמויות

**תיאור:** תוכנית השתלמויות למחלקה החדשה, Student Welfare (601). בשלב ג ראינו שאף אחד מ-1,101 העובדים שלה לא עשה השתלמות, וזו התוכנית שמטפלת בזה. התוכנית מזמנת את **הפונקציה `fn_training_gap_report`** ואת **הפרוצדורה `pr_assign_training`**:
1. מקבלת מהפונקציה את ה-Ref Cursor, קוראת ממנו שורה אחר שורה עם `FETCH`, מדפיסה את 5 העובדים הראשונים וסופרת את כולם.
2. רושמת אותם לקורס 203, "Academic Advising & Student Retention Best Practices", קורס שמתאים לצוות של מעונות וחדר אוכל. הקורס מתקיים באולם או מקוון, ויש בו 100 מקומות: נרשמים 100 העובדים שמחכים הכי הרבה זמן, והשאר ממתינים לקורס הבא.
3. מריצה את הפונקציה שוב, כדי להראות כמה עובדים עוד צריכים השתלמות.

</div>

```sql
-- =====================================================================
--  Stage D - Main program 1: training plan for the Student Welfare department
--
--  Calls:  fn_training_gap_report (function, returns a ref cursor)
--          pr_assign_training     (procedure)
--
--  1. Gets the ref cursor of employees in department 601 (Student Welfare)
--     who need training, reads it row by row, prints the first 5 and
--     counts them all.
--  2. Sends them to course 203, "Academic Advising & Student
--     Retention Best Practices" (a course that fits dorm and dining staff).
--     The course is held in a lecture hall / online and has 100 seats,
--     so the 100 who waited longest get in and the rest wait for the next one.
--  3. Runs the report again to show how many still need training.
-- =====================================================================

DO $$
DECLARE
  c_main_department CONSTANT INT  := 601;               -- Student Welfare
  c_main_course     CONSTANT INT  := 203;
  c_course_date     CONSTANT DATE := DATE '2026-12-01';
  c_max_seats       CONSTANT INT  := 100;

  v_cur     refcursor;
  v_row     RECORD;
  v_before  INT := 0;
  v_after   INT := 0;
BEGIN
  RAISE NOTICE '===== Step 1: who needs training =====';
  v_cur := fn_training_gap_report(c_main_department, 2);

  LOOP
    FETCH v_cur INTO v_row;
    EXIT WHEN NOT FOUND;
    v_before := v_before + 1;
    IF v_before <= 5 THEN
      RAISE NOTICE '  #% staff % - % (%), last training: %',
                   v_before, v_row.staff_id, v_row.full_name, v_row.staff_type,
                   COALESCE(v_row.last_training_date::TEXT, 'never');
    END IF;
  END LOOP;
  CLOSE v_cur;
  RAISE NOTICE '  ... % employees in the cursor', v_before;

  RAISE NOTICE '===== Step 2: send them to a course =====';
  CALL pr_assign_training(c_main_department, c_main_course, c_course_date, 2, c_max_seats);

  RAISE NOTICE '===== Step 3: the report again =====';
  v_cur := fn_training_gap_report(c_main_department, 2);
  LOOP
    FETCH v_cur INTO v_row;
    EXIT WHEN NOT FOUND;
    v_after := v_after + 1;
  END LOOP;
  CLOSE v_cur;

  RAISE NOTICE 'Employees who need training: before % -> after %', v_before, v_after;
END $$;
```

<div dir="rtl">

**הוכחה – לפני 1,101 עובדים, נרשמו 100, ואחרי 1,001 (ממתינים לקורס הבא):**

</div>

```
NOTICE:  ===== Step 1: who needs training =====
NOTICE:  Training gap report - department 601 (Student Welfare), no training since 2024-12-30
NOTICE:    Cashier : 601 employees need training
NOTICE:    Dorm manager : 500 employees need training
NOTICE:    Total: 1101 employees
NOTICE:    #1 staff 1 - Eliya Weiss (Dorm manager), last training: never
NOTICE:    #2 staff 2 - Yaakov Ofer (Dorm manager), last training: never
NOTICE:    #3 staff 3 - Yaara Biton (Dorm manager), last training: never
NOTICE:    #4 staff 4 - Hodaya Paz (Dorm manager), last training: never
NOTICE:    #5 staff 5 - Yocheved Rubin (Dorm manager), last training: never
NOTICE:    ... 1101 employees in the cursor
NOTICE:  ===== Step 2: send them to a course =====
NOTICE:  Course "Academic Advising & Student Retention Best Practices" (Student Counseling & Support Center) on 2026-12-01 for department Student Welfare:
NOTICE:    added: 100 of 100 seats, skipped (onboarding): 0, skipped (already registered): 0
NOTICE:    waiting list (course full): 1001
NOTICE:  ===== Step 3: the report again =====
NOTICE:  Training gap report - department 601 (Student Welfare), no training since 2024-12-30
NOTICE:    Cashier : 551 employees need training
NOTICE:    Dorm manager : 450 employees need training
NOTICE:    Total: 1001 employees
NOTICE:  Employees who need training: before 1101 -> after 1001
DO
```

<div dir="rtl">

**צילום המסך מ-pgAdmin:**

<img src="screens/main_training_plan.png" alt="main_training_plan" width="750">

## תוכנית ראשית 2 – העלאות לאחראי מעונות

**תיאור:** ההעלאה השנתית לאחראי המעונות, לפי התפוסה בבניינים שלהם בתאריך הייחוס, 1.12.2025 (אותו תאריך כמו בשלבים ב ו-ג). התוכנית מזמנת את **הפונקציה `fn_manager_bonus_pct`** ואת **הפרוצדורה `pr_dorm_manager_raises`**:
1. מחשבת עם הפונקציה את ההעלאה של כל אחד מ-500 האחראים, סופרת כמה מגיע לכל דרגה, ומדפיסה את 3 האחראים עם הבניינים המלאים ביותר.
2. מריצה את הפרוצדורה, שנותנת את ההעלאות.
3. קוראת מ-`salary_history` (עם `SELECT INTO` לרשומה) מה נרשם: כמה שינויים, וכמה כסף הם הוסיפו.

</div>

```sql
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
```

<div dir="rtl">

**הוכחה – החישוב בשלב 1 והעדכון בשלב 2 מתאימים (15, 106, 169 ו-210), וההיסטוריה מראה 290 שינויים:**

</div>

```
NOTICE:  ===== Step 1: raise earned by each dorm manager =====
NOTICE:    5%: 15   3%: 106   1.5%: 169   0%: 210
NOTICE:    manager 38: occupancy 50.0 percent -> raise 5 percent
NOTICE:    manager 454: occupancy 50.0 percent -> raise 5 percent
NOTICE:    manager 458: occupancy 44.4 percent -> raise 5 percent
NOTICE:  ===== Step 2: give the raises =====
NOTICE:  Dorm manager raises by occupancy on 2025-12-01:
NOTICE:    5%: 15   3%: 106   1.5%: 169   no raise (low occupancy): 210
NOTICE:    already raised this year: 0   errors: 0
NOTICE:    added monthly salary cost: 103266.25
NOTICE:  ===== Step 3: salary_history =====
NOTICE:    290 rows written, total 103266.25, smallest raise 180.00, largest raise 975.00
DO
```

<div dir="rtl">

**צילום המסך מ-pgAdmin:**

<img src="screens/main_dorm_raises.png" alt="main_dorm_raises" width="750">

## גיבוי

גיבוי של המסד אחרי כל ההרצות: [backup4.backup](backup4.backup). בדקנו שהוא משוחזר בלי שגיאות למסד ריק: 20 טבלאות (19 משלב ג ועוד `salary_history`), שתי הפונקציות, שתי הפרוצדורות, שני הטריגרים ו-291 שורות בהיסטוריית השכר.

</div>

```
docker exec PostgreSQL_DB pg_dump -U <user> -d college_db -Fc --no-owner --no-privileges -f /tmp/backup4.backup
docker cp PostgreSQL_DB:/tmp/backup4.backup "Stage D/backup4.backup"
```

<div dir="rtl">

## קבצי השלב

| קובץ | תוכן |
|---:|---:|
| [AlterTable.sql](AlterTable.sql) | השינויים בטבלאות |
| [fn_training_gap_report.sql](fn_training_gap_report.sql) | פונקציה 1 |
| [fn_manager_bonus_pct.sql](fn_manager_bonus_pct.sql) | פונקציה 2 |
| [pr_assign_training.sql](pr_assign_training.sql) | פרוצדורה 1 |
| [pr_dorm_manager_raises.sql](pr_dorm_manager_raises.sql) | פרוצדורה 2 |
| [trg_salary_change.sql](trg_salary_change.sql) | טריגר 1 (UPDATE) |
| [trg_room_capacity.sql](trg_room_capacity.sql) | טריגר 2 (INSERT, UPDATE) |
| [main_training_plan.sql](main_training_plan.sql) | תוכנית ראשית 1 |
| [main_dorm_raises.sql](main_dorm_raises.sql) | תוכנית ראשית 2 |
| [Tests.sql](Tests.sql) | הרצה של כל תוכנית לבד, כולל החריגות |
| [screens/](screens) | 19 צילומי מסך של ההרצות מ-pgAdmin |
| [backup4.backup](backup4.backup) | גיבוי המסד |

</div>
