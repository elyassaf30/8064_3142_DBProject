<div dir="rtl">

# דוח שלב ב – שאילתות ואילוצים

[חזרה לדף הראשי](../README.md)

## תוכן עניינים

1. [הקדמה](#הקדמה)
2. [שינויים לעומת שלב א](#שינויים-לעומת-שלב-א)
3. [שאילתות SELECT](#שאילתות-select)
4. [שאילתות UPDATE](#שאילתות-update)
5. [שאילתות DELETE](#שאילתות-delete)
6. [ROLLBACK ו-COMMIT](#rollback-ו-commit)
7. [אילוצים](#אילוצים)
8. [אינדקסים](#אינדקסים)
9. [בדיקות תקינות ותיקון נתונים](#בדיקות-תקינות-ותיקון-נתונים)
10. [גיבוי](#גיבוי)
11. [קבצי השלב](#קבצי-השלב)

## הקדמה

בשלב הזה כתבנו שאילתות על המסד של שלב א. כל שאילתת SELECT מתאימה לאחד מארבעת המסכים של המערכת (מסך ראשי, מעונות, חדר אוכל, סטודנטים), שתיים לכל מסך.

- **המסד:** כל ההרצות נעשו על המסד ששוחזר מהגיבוי של שלב א (22.11.2026). לא בנינו את המסד מחדש: כל השינויים נעשו על הנתונים הקיימים, כמו במסד אמיתי.
- **מדידת זמנים:** לכל שאילתה מופיע זמן הריצה ב-pgAdmin. בשאילתות הכפולות מדדנו גם עם `EXPLAIN ANALYZE`, שמודד את זמן החישוב בלבד, בלי זמן התצוגה. מספר ה-Buffers הוא מספר דפי הנתונים שהמסד קרא. הוא לא משתנה בין הרצות, ולכן הוא ההשוואה היציבה ביותר.
- **תאריך ייחוס:** בנתונים יש שיבוצים לשנים 2021-2026. בשאילתות שבודקות "מי גר במעונות" השתמשנו בתאריך 1.12.2025, באמצע שנת הלימודים האחרונה שיש לה נתונים.
- **סדר ההרצה:** את עדכון המחירים (עדכון 1) הרצנו לפני שאילתות 2, 5 ו-6, כי לפני העדכון המחירים לא היו הגיוניים והסכומים בשאילתות האלה היו מטעים.

## שינויים לעומת שלב א

> **חשוב:** אלה כל השינויים שעשינו במסד בשלב הזה. כולם נעשו בפקודות `ALTER TABLE`, `UPDATE`, `DELETE` ו-`INSERT` על המסד הקיים. ה-ERD לא עודכן, לפי ההנחיות.

| # | שינוי | פקודה | סיבה |
|---|---|---|---|
| 1 | מחירי כל 1,000 המנות חושבו מחדש לפי סוג המנה והגודל | UPDATE | המחירים לא היו הגיוניים (שתייה ב-83 ש"ח, מנה קטנה יקרה מגדולה) |
| 2 | הנחה של 5% בשכר הדירה ל-96 שיבוצים של סטודנטים שמלמדים שיעורי עזר | UPDATE | מדיניות הטבה למורים פרטיים |
| 3 | 247 חדרי יחיד בבניינים עמוסים הוסבו לחדרים זוגיים | UPDATE | ניצול טוב יותר של בניינים מבוקשים |
| 4 | נמחקו 100 אנשי צוות בלי תפקיד | DELETE | לא היה להם תפקיד במערכת |
| 5 | נמחקו מנויי כושר ושיבוצים שהסתיימו לפני יותר מ-4 שנים | DELETE | ניקוי ארכיון |
| 6 | נוספו 3 אילוצים: מסלולי מנוי, מספר חדר לפי קומה, שיעור עד 4 שעות | ALTER TABLE | ראו [אילוצים](#אילוצים) |
| 7 | נוספו 3 אינדקסים | CREATE INDEX | ראו [אינדקסים](#אינדקסים) |
| 8 | נוסף קופאי "General Register" (מספר 1201), ו-2,001 רכישות הועברו אליו | INSERT, UPDATE | רכישות שנרשמו לפני שהקופאי התחיל לעבוד |
| 9 | נמחקו 103 שיבוצים של סטודנטים מתחת לגיל 16 (הסטודנטים עצמם נשארו) | DELETE | שיבוץ שלא היה צריך להתקבל |

## שאילתות SELECT

### שאילתות בשתי צורות

#### שאילתה 1 – סיכום הצוות לפי תפקיד ושנת קליטה (מסך ראשי)

לכל תפקיד (אחראי מעונות, קופאי, בלי תפקיד) ולכל שנת קליטה: כמה עובדים התקבלו, הוותק הממוצע שלהם היום, וכמה עובדים יש בתפקיד בסך הכל. במסך הראשי זה מוצג כטבלת סיכום של כוח האדם באגף.

**צורה A** – מעבר אחד על טבלת העובדים, עם שני חיבורים חיצוניים וקיבוץ:

</div>

```sql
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
```

<div dir="rtl">

<img src="screens/q1a_run.png" width="800">
<img src="screens/q1a_time.png" width="800">
<img src="screens/q1a_explain.png" width="800">
<img src="screens/q1a_exectime.png" width="800">

**צורה B** – שלוש שאילתות נפרדות, אחת לכל תפקיד, שמחוברות עם `UNION ALL`:

</div>

```sql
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
```

<div dir="rtl">

<img src="screens/q1b_run.png" width="800">
<img src="screens/q1b_time.png" width="800">
<img src="screens/q1b_explain.png" width="800">
<img src="screens/q1b_exectime.png" width="800">

| | צורה A | צורה B |
|---|---|---|
| זמן חישוב (Execution Time) | 2.1 ms | 4.4 ms |
| Planning Time | 0.3 ms | 1.4 ms |
| דפי נתונים (Buffers) | 23 | 92 |

**מה יעיל יותר ולמה:** צורה A. היא עוברת על טבלת העובדים פעם אחת. צורה B עוברת עליה שלוש פעמים, ובכל חלק מריצה בדיקות נוספות בטבלאות התפקידים, ולכן קוראת פי 4 יותר דפים. גם זמן התכנון של B ארוך יותר, כי יש בה יותר שאילתות לתכנן.

#### שאילתה 3 – תפוסה בכל בניין (מסך מעונות)

לכל בניין: שם, קמפוס, האחראי, מספר המיטות, מספר הדיירים בתאריך הייחוס, ואחוז התפוסה. מאפשר לאחראי המעונות לראות אילו בניינים מלאים ואילו ריקים.

**צורה A** – חישוב הקיבולת והדיירים פעם אחת לכל בניין (תת-שאילתות ב-FROM), ואז חיבור:

</div>

```sql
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
```

<div dir="rtl">

<img src="screens/q3a_run.png" width="800">
<img src="screens/q3a_time.png" width="800">
<img src="screens/q3a_explain.png" width="800">
<img src="screens/q3a_exectime.png" width="800">

**צורה B** – תתי-שאילתות בתוך ה-SELECT, שרצות מחדש לכל בניין:

</div>

```sql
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
```

<div dir="rtl">

<img src="screens/q3b_run.png" width="800">
<img src="screens/q3b_time.png" width="800">
<img src="screens/q3b_explain.png" width="800">
<img src="screens/q3b_exectime.png" width="800">

| | צורה A | צורה B |
|---|---|---|
| זמן חישוב (Execution Time) | 4.7 ms | 354.9 ms |
| דפי נתונים (Buffers) | 87 | 54,578 |
| זמן ב-pgAdmin | 134 ms | 678 ms |

**מה יעיל יותר ולמה:** צורה A, ובהפרש גדול (פי 75). בצורה B יש 5 תתי-שאילתות שרצות **לכל אחד מ-500 הבניינים**, כלומר כ-2,500 שאילתות קטנות, וכל אחת סורקת מחדש את טבלת השיבוצים. צורה A מחשבת את הקיבולת ואת מספר הדיירים לכל הבניינים בבת אחת, ורק אז מחברת. העיקרון: עדיף לחשב פעם אחת ולחבר, מאשר לחשב מחדש לכל שורה.

#### שאילתה 4 – חדרים פנויים בתאריך מסוים (מסך מעונות)

כל החדרים שאין בהם שיבוץ פעיל בתאריך הייחוס, עם הבניין, הקמפוס, הקומה והקיבולת. משמש את טופס השיבוץ: בוחרים חדר מתוך הרשימה הזו.

**צורה A** – `NOT EXISTS`:

</div>

```sql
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
```

<div dir="rtl">

<img src="screens/q4a_run.png" width="800">
<img src="screens/q4a_time.png" width="800">
<img src="screens/q4a_explain.png" width="800">
<img src="screens/q4a_exectime.png" width="800">

**צורה B** – `LEFT JOIN` והשארת השורות שלא נמצאה להן התאמה (`IS NULL`):

</div>

```sql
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
```

<div dir="rtl">

<img src="screens/q4b_run.png" width="800">
<img src="screens/q4b_time.png" width="800">
<img src="screens/q4b_explain.png" width="800">
<img src="screens/q4b_exectime.png" width="800">

| | צורה A | צורה B |
|---|---|---|
| סוג החיבור בתוכנית | Hash Right **Anti** Join | Hash Right Join + סינון |
| זמן חישוב (Execution Time) | 5.9 ms | 7.8 ms |
| דפי נתונים (Buffers) | 5,650 | 5,650 |

**מה יעיל יותר ולמה:** צורה A. שתי הצורות קוראות בדיוק אותם נתונים (אותו מספר דפים), וההבדל הוא באופן החיבור. `NOT EXISTS` מתורגם ל-Anti Join, שעוצר ברגע שנמצא שיבוץ אחד לחדר, כי שיבוץ אחד מספיק כדי לדעת שהחדר לא פנוי. ב-`LEFT JOIN` המסד מחבר קודם את כל השיבוצים המתאימים לכל חדר, ורק אחר כך מסנן. כששואלים "האם קיים", עדיף `NOT EXISTS`.

#### שאילתה 5 – מנות שנמכרו יותר מהממוצע בקטגוריה שלהן (מסך חדר אוכל)

לכל קטגוריה בתפריט: המנות שנמכרו יותר מהמנה הממוצעת באותה קטגוריה, עם המחיר, הכמות שנמכרה, הממוצע של הקטגוריה וההכנסה. עוזר להחליט אילו מנות להשאיר בתפריט.

**צורה A** – תת-שאילתה מתואמת: הממוצע של הקטגוריה מחושב מחדש לכל מנה:

</div>

```sql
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
```

<div dir="rtl">

<img src="screens/q5a_run.png" width="800">
<img src="screens/q5a_time.png" width="800">
<img src="screens/q5a_explain.png" width="800">
<img src="screens/q5a_exectime.png" width="800">

**צורה B** – חישוב המכירות לכל מנה והממוצע לכל קטגוריה פעם אחת (`WITH`), ואז חיבור:

</div>

```sql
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
```

<div dir="rtl">

<img src="screens/q5b_run.png" width="800">
<img src="screens/q5b_time.png" width="800">
<img src="screens/q5b_explain.png" width="800">
<img src="screens/q5b_exectime.png" width="800">

| | צורה A | צורה B |
|---|---|---|
| זמן חישוב (Execution Time) | 13,891 ms | 21.6 ms |
| דפי נתונים (Buffers) | 863,019 | 462 |
| זמן ב-pgAdmin | 5.7 שניות | 164 ms |

**מה יעיל יותר ולמה:** צורה B, מהירה פי מאות. בצורה A הממוצע של הקטגוריה מחושב **פעמיים לכל מנה** (בעמודה ובתנאי ה-HAVING), ובכל חישוב המסד סורק את כל 75,000 השורות של הפריטים ברכישות. צורה B סוכמת את המכירות של כל מנה פעם אחת, מחשבת את הממוצע של כל קטגוריה פעם אחת, ורק אז מחברת. (זמן ה-EXPLAIN של צורה A גבוה מההרצה הרגילה, כי המדידה עצמה מוסיפה זמן בכל אחת ממאות אלפי החזרות.)

### שאילתות נוספות

#### שאילתה 2 – הכנסות חדר האוכל לפי שנה, חודש ואמצעי תשלום (מסך ראשי)

לכל חודש ואמצעי תשלום: מספר הרכישות, ההכנסה, והסכום הממוצע לרכישה. במסך הראשי זה מוצג כגרף הכנסות לפי חודשים.

</div>

```sql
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
```

<div dir="rtl">

<img src="screens/q2_run.png" width="800">
<img src="screens/q2_time.png" width="800">

זמן ריצה: 264 ms, 232 שורות.

#### שאילתה 6 – ביצועי הקופאים לפי שנה (מסך חדר אוכל)

לכל קופאי ולכל שנה: המשמרת, הקופה, מספר הרכישות, ההכנסה, והסכום הממוצע לרכישה. התת-שאילתה מחשבת קודם את הסכום של כל רכישה, ואז מקבצים לפי קופאי ושנה.

</div>

```sql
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
```

<div dir="rtl">

<img src="screens/q6_run.png" width="800">
<img src="screens/q6_time.png" width="800">

זמן ריצה: 261 ms, 3,000 שורות (600 קופאים × 5 שנים).

#### שאילתה 7 – כרטיס סטודנט (מסך סטודנטים)

חיפוש סטודנט לפי שם משפחה, ולכל אחד: פרטים, גיל, השיבוץ האחרון במעונות, המנוי האחרון לחדר הכושר, ומספר שיעורי העזר שלו כתלמיד וכמורה. בדוגמה חיפשנו את שם המשפחה Hoffman.

</div>

```sql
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
```

<div dir="rtl">

<img src="screens/q7_run.png" width="800">
<img src="screens/q7_time.png" width="800">

זמן ריצה: 132 ms, 33 שורות.

#### שאילתה 8 – מורים פרטיים שלימדו יותר שעות מהממוצע (מסך סטודנטים)

הסטודנטים שלימדו שיעורי עזר יותר שעות מהמורה הממוצע: מספר השיעורים, סך השעות, מספר התלמידים והקורסים השונים, ותאריך השיעור האחרון.

</div>

```sql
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
```

<div dir="rtl">

<img src="screens/q8_run.png" width="800">
<img src="screens/q8_time.png" width="800">

זמן ריצה: 172 ms, 945 שורות.

## שאילתות UPDATE

#### עדכון 1 – עדכון מחירי התפריט

המחיר החדש של כל מנה = מחיר בסיס לפי סוג המנה (שתייה 8, שייק 14, קינוח וחטיף 12, סלט/מרק/תוספת 18, כריך 22, מנה עיקרית 32) × מקדם לפי הגודל (קטן 0.75, רגיל 1, גדול 1.3, משפחתי 2.5) × תוספת קטנה של 0-15% כדי שלא כל המנות יעלו אותו דבר, מעוגל למחיר שנגמר ב-.90. אחרי העדכון מנה קטנה תמיד זולה מגדולה.

</div>

```sql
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
```

<div dir="rtl">

לפני (טווח המחירים לכל סוג מנה):

<img src="screens/u1_before.png" width="800">

ההרצה (1,000 מנות עודכנו):

<img src="screens/u1_run_code.png" width="800">
<img src="screens/u1_run.png" width="800">

אחרי:

<img src="screens/u1_after.png" width="800">

#### עדכון 2 – הנחה של 5% בשכר הדירה לסטודנטים שמלמדים

סטודנט שלימד לפחות 5 שעות של שיעורי עזר בתקופת השיבוץ מקבל 5% הנחה בשכר הדירה של אותו שיבוץ. העדכון הזה הורץ בתוך טרנזקציה עם COMMIT, והצילומים שלו נמצאים בסעיף [ROLLBACK ו-COMMIT](#rollback-ו-commit).

</div>

```sql
UPDATE ASSIGNED_TO a
SET monthly_rent = ROUND(a.monthly_rent * 0.95, 0)
WHERE (SELECT COALESCE(SUM(t.hours), 0)
       FROM TUTORING_SESSION t
       WHERE t.tutor_id = a.student_id
         AND t.session_date >= a.start_date
         AND t.session_date <  a.end_date) >= 5;
```

<div dir="rtl">

#### עדכון 3 – הסבת חדרי יחיד לחדרים זוגיים בבניינים עמוסים

בבניינים שגרים בהם לפחות 4 סטודנטים בתאריך הייחוס, כל חדר יחיד הופך לחדר זוגי.

</div>

```sql
UPDATE ROOM r
SET capacity = 2
WHERE r.capacity = 1
  AND r.building_id IN (SELECT building_id
                        FROM ASSIGNED_TO
                        WHERE DATE '2025-12-01' >= start_date
                          AND DATE '2025-12-01' <  end_date
                        GROUP BY building_id
                        HAVING COUNT(*) >= 4);
```

<div dir="rtl">

לפני (בשורה 4: Alon 12, חדר 201, קיבולת 1):

<img src="screens/u3_before.png" width="800">

ההרצה (247 חדרים עודכנו):

<img src="screens/u3_run_code.png" width="800">

אחרי (Alon 12, חדר 201, קיבולת 2):

<img src="screens/u3_after.png" width="800">

## שאילתות DELETE

#### מחיקה 1 – אנשי צוות בלי תפקיד

אנשי צוות שאינם אחראי מעונות ואינם קופאים, ושאף טבלה אחרת לא מפנה אליהם. אחראי מעונות או קופאי אי אפשר למחוק, כי יש להם בניינים או רכישות.

</div>

```sql
DELETE FROM STAFF_MEMBER s
WHERE NOT EXISTS (SELECT 1 FROM DORM_MANAGER d WHERE d.staff_id = s.staff_id)
  AND NOT EXISTS (SELECT 1 FROM CASHIER      c WHERE c.staff_id = s.staff_id);
```

<div dir="rtl">

לפני (100 אנשי צוות):

<img src="screens/d1_before.png" width="800">

ההרצה:

<img src="screens/d1_run.png" width="800">

אחרי (אין תוצאות):

<img src="screens/d1_after.png" width="800">

#### מחיקה 2 – ניקוי ארכיון: מנויי כושר שהסתיימו לפני יותר מ-4 שנים

</div>

```sql
DELETE FROM GYM_MEMBERSHIP
WHERE end_date < CURRENT_DATE - INTERVAL '4 years';
```

<div dir="rtl">

לפני (מספר המנויים לפי שנת הסיום):

<img src="screens/d2_before.png" width="800">

ההרצה (1,656 מנויים נמחקו):

<img src="screens/d2_run.png" width="800">

אחרי (נשארו 844 מנויים):

<img src="screens/d2_after.png" width="800">

#### מחיקה 3 – ניקוי ארכיון: שיבוצים שהסתיימו לפני יותר מ-4 שנים

</div>

```sql
DELETE FROM ASSIGNED_TO
WHERE end_date < CURRENT_DATE - INTERVAL '4 years';
```

<div dir="rtl">

לפני (מספר השיבוצים לפי שנת הסיום):

<img src="screens/d3_before.png" width="800">

ההרצה (1,350 שיבוצים נמחקו):

<img src="screens/d3_run.png" width="800">

אחרי (נשארו 5,400 שיבוצים):

<img src="screens/d3_after.png" width="800">

## ROLLBACK ו-COMMIT

הקוד המלא נמצא בקובץ `RollbackCommit.sql`.

### ROLLBACK

מישהו הכפיל בטעות את המחירים של הקטגוריה "American Hot Drinks" (במקום להעלות ב-10%). רואים את הטעות ומבטלים.

</div>

```sql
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
```

<div dir="rtl">

אחרי העדכון, בתוך הטרנזקציה (Beef Regular עולה 15.80, ליד שם המסד מופיע שעון של טרנזקציה פתוחה):

<img src="screens/rollback_update.png" width="800">

הביטול:

<img src="screens/rollback_rollback.png" width="800">

אחרי הביטול המחירים חזרו (Beef Regular חזר ל-7.90):

<img src="screens/rollback_after.png" width="800">

### COMMIT

עדכון 2 (הנחה בשכר הדירה) בתוך טרנזקציה.

לפני (96 שיבוצים, בשורה הראשונה סטודנט 100153 משלם 2,520):

<img src="screens/commit_before.png" width="800">

העדכון, בתוך טרנזקציה פתוחה:

<img src="screens/commit_update.png" width="800">

לפני ה-COMMIT (סטודנט 100153 משלם 2,394):

<img src="screens/commit_middle.png" width="800">

ה-COMMIT:

<img src="screens/commit_commit.png" width="800">

אחרי ה-COMMIT השינוי נשאר (2,394):

<img src="screens/commit_after.png" width="800">

## אילוצים

הקוד המלא נמצא בקובץ `Constraints.sql`. לפני שהוספנו כל אילוץ בדקנו שהנתונים הקיימים עומדים בו.

#### אילוץ 1 – מנוי לחדר כושר לפי מסלול

**מוטיבציה:** בשלב א מנוי יכול היה להיות בכל אורך. בחדר כושר אמיתי יש מסלולים קבועים: חודש, 3 חודשים, חצי שנה ושנה. **תועלת:** אי אפשר להכניס מנוי באורך שלא קיים במחירון, למשל מנוי של חודשיים. הטווחים (למשל 28-31 ימים לחודש) מאפשרים חודשים באורכים שונים.

</div>

```sql
ALTER TABLE GYM_MEMBERSHIP
ADD CONSTRAINT chk_gym_plan CHECK (
       (end_date - start_date) BETWEEN 28  AND 31
    OR (end_date - start_date) BETWEEN 87  AND 92
    OR (end_date - start_date) BETWEEN 178 AND 184
    OR (end_date - start_date) BETWEEN 362 AND 366);
```

<div dir="rtl">

<img src="screens/c1_alter.png" width="800">

ניסיון להכניס מנוי של חודשיים נכשל:

<img src="screens/c1_fail.png" width="800">

#### אילוץ 2 – מספר החדר מתחיל במספר הקומה

**מוטיבציה:** במעונות, חדר 305 נמצא בקומה 3. בשלב א אפשר היה להכניס חדר 507 בקומה 3. **תועלת:** מונע סתירה בין מספר החדר לקומה, וסטודנט יכול למצוא את החדר לפי המספר שלו.

</div>

```sql
ALTER TABLE ROOM
ADD CONSTRAINT chk_room_number_floor CHECK (room_number / 100 = floor);
```

<div dir="rtl">

<img src="screens/c2_alter.png" width="800">

ניסיון להכניס חדר 507 בקומה 3 נכשל:

<img src="screens/c2_fail.png" width="800">

#### אילוץ 3 – שיעור עזר אחד נמשך עד 4 שעות

**מוטיבציה:** שיעור עזר ארוך מ-4 שעות ברצף לא הגיוני, וכנראה מעיד על טעות בהקלדה. **תועלת:** מונע רישום שגוי, שהיה משפיע גם על חישוב השעות של המורה (למשל בעדכון 2, ההנחה בשכר הדירה).

</div>

```sql
ALTER TABLE TUTORING_SESSION
ADD CONSTRAINT chk_tutoring_max_4_hours CHECK (hours <= 4);
```

<div dir="rtl">

<img src="screens/c3_alter.png" width="800">

ניסיון להכניס שיעור של 4.5 שעות נכשל:

<img src="screens/c3_fail.png" width="800">

## אינדקסים

הקוד המלא נמצא בקובץ `Index.sql`. לכל אינדקס הרצנו אותה שאילתה עם `EXPLAIN ANALYZE` לפני ואחרי יצירת האינדקס.

| אינדקס | שאילתת הבדיקה | לפני | אחרי |
|---|---|---|---|
| `idx_purchase_date` על `MEAL_PURCHASE(purchase_date)` | מכירות חודש ספטמבר 2026 לפי אמצעי תשלום | 6.5 ms, Seq Scan | 1.4 ms, Bitmap Index Scan |
| `idx_purchase_cashier` על `MEAL_PURCHASE(cashier_id)` | הרכישות של קופאי אחד | 3.2 ms, Seq Scan | 0.25 ms, Bitmap Index Scan |
| `idx_includes_item` על `INCLUDES(item_id)` | כמה פעמים נמכרה מנה אחת | 15.7 ms, Seq Scan | 0.22 ms, Bitmap Index Scan |

**הסבר התוצאות:** בלי אינדקס, המסד סורק את כל הטבלה (Seq Scan) וזורק את רוב השורות. למשל, בבדיקה הראשונה הוא קרא 30,000 רכישות וזרק 29,537 מהן. עם אינדקס, המסד מוצא ישר את השורות המתאימות. ההבדל גדל ככל שהטבלה גדולה יותר והתוצאה קטנה יותר: בטבלת הפריטים ברכישות (75,000 שורות) השאילתה נעשתה מהירה פי 70.

**מוטיבציה ותועלת לכל אינדקס:**
- **תאריך הרכישה:** המסך הראשי מציג מכירות לפי תקופה (היום, החודש). בלי אינדקס כל הצגה של המסך סורקת את כל הרכישות מאז 2022.
- **הקופאי ברכישה:** במסך חדר האוכל מציגים את הרכישות של קופאי, ושאילתה 6 מקבצת לפי קופאי. בנוסף, PostgreSQL לא יוצר אינדקס אוטומטית על מפתח זר.
- **המנה בפריטים ברכישה:** המפתח הראשי של הטבלה הוא (purchase_id, item_id), ולכן אי אפשר להשתמש בו כדי לחפש לפי מנה בלבד. האינדקס עוזר לכל שאילתה על מכירות של מנה, כמו שאילתה 5.

**מחיר האינדקסים:** כל אינדקס תופס מקום, ומאט מעט כל הכנסה של רכישה חדשה, כי צריך לעדכן גם אותו. בחדר אוכל יש הרבה יותר קריאות מהכנסות, ולכן זה משתלם.

### צילומים

**אינדקס 1** – לפני:

<img src="screens/i1_before_top.png" width="800">
<img src="screens/i1_before_bottom.png" width="800">

יצירת האינדקס ואחרי:

<img src="screens/i1_create.png" width="800">
<img src="screens/i1_after_top.png" width="800">
<img src="screens/i1_after_bottom.png" width="800">

**אינדקס 2** – לפני:

<img src="screens/i2_before.png" width="800">

יצירת האינדקס ואחרי:

<img src="screens/i2_create.png" width="800">
<img src="screens/i2_after_top.png" width="800">
<img src="screens/i2_after_bottom.png" width="800">

**אינדקס 3** – לפני:

<img src="screens/i3_before.png" width="800">

יצירת האינדקס ואחרי:

<img src="screens/i3_create.png" width="800">
<img src="screens/i3_after_top.png" width="800">
<img src="screens/i3_after_bottom.png" width="800">

## בדיקות תקינות ותיקון נתונים

מעבר לדרישות, בדקנו את הנתונים כמו שמוסד אמיתי היה בודק, ומצאנו שתי בעיות. תיקנו אותן בלי למחוק אנשים מהמערכת.

#### בדיקה 1 – רכישות שנרשמו לפני שהקופאי התחיל לעבוד

</div>

```sql
SELECT COUNT(*)                                   AS bad_purchases,
       MIN(p.purchase_date)                       AS first_bad,
       MAX(p.purchase_date)                       AS last_bad,
       COUNT(DISTINCT p.cashier_id)               AS cashiers_involved
FROM MEAL_PURCHASE p
JOIN STAFF_MEMBER s ON s.staff_id = p.cashier_id
WHERE p.purchase_date < s.hire_date;
```

<div dir="rtl">

נמצאו 2,001 רכישות כאלה, של 75 קופאים:

<img src="screens/b1_before.png" width="800">

**התיקון:** הוספנו קופאי בשם "General Register", שמייצג את הקופה הכללית, והעברנו אליו את הרכישות האלה. הרכישות עצמן נשארו, כי הן קרו באמת, ורק הרישום של הקופאי היה שגוי.

</div>

```sql
INSERT INTO STAFF_MEMBER (staff_id, first_name, last_name, phone, hire_date)
VALUES (1201, 'General', 'Register', '0500000000', DATE '2000-01-01');

INSERT INTO CASHIER (staff_id, register_number, shift)
VALUES (1201, 1, 'morning');

UPDATE MEAL_PURCHASE p
SET cashier_id = 1201
FROM STAFF_MEMBER s
WHERE s.staff_id = p.cashier_id
  AND p.purchase_date < s.hire_date;
```

<div dir="rtl">

<img src="screens/b1_fix.png" width="800">

אחרי התיקון לא נשארו רכישות כאלה:

<img src="screens/b1_after.png" width="800">

#### בדיקה 2 – שיבוצים של סטודנטים מתחת לגיל 16

</div>

```sql
SELECT s.student_id, s.first_name, s.last_name, s.birth_date, a.start_date,
       EXTRACT(YEAR FROM age(a.start_date, s.birth_date))::int AS age_at_start
FROM ASSIGNED_TO a
JOIN STUDENT s ON s.student_id = a.student_id
WHERE a.start_date < s.birth_date + INTERVAL '16 years'
ORDER BY age_at_start, s.student_id;
```

<div dir="rtl">

נמצאו 103 שיבוצים של סטודנטים בני 14-15 (שיבוצים ישנים נוספים כבר נמחקו קודם במחיקה 3):

<img src="screens/b2_before.png" width="800">

**התיקון:** מחקנו את השיבוצים האלה בלבד. הסטודנטים עצמם נשארו במערכת. לא שינינו את תאריך הלידה, כי אי אפשר "להגדיל" אדם אמיתי. השיבוץ הוא מה שלא היה צריך להתקבל.

</div>

```sql
DELETE FROM ASSIGNED_TO a
USING STUDENT s
WHERE s.student_id = a.student_id
  AND a.start_date < s.birth_date + INTERVAL '16 years';
```

<div dir="rtl">

<img src="screens/b2_fix.png" width="800">

אחרי התיקון לא נשארו שיבוצים כאלה:

<img src="screens/b2_after.png" width="800">

## גיבוי

גיבוי של המסד אחרי כל השינויים של השלב, בשורת פקודה: `backup2.backup`

</div>

```
docker exec PostgreSQL_DB pg_dump -U welfare_user -d welfare_restore -F c -f /tmp/backup2.backup
docker cp PostgreSQL_DB:/tmp/backup2.backup "Stage B/backup2.backup"
```

<div dir="rtl">

<img src="screens/backup2.png" width="800">

## קבצי השלב

| קובץ | תוכן |
|---|---|
| `Queries.sql` | 8 שאילתות SELECT (4 בשתי צורות), 3 UPDATE, 3 DELETE, ובדיקות התקינות |
| `RollbackCommit.sql` | דוגמת ROLLBACK ודוגמת COMMIT |
| `Constraints.sql` | 3 האילוצים וניסיונות ההכנסה שנכשלים |
| `Index.sql` | 3 האינדקסים ושאילתות המדידה |
| `backup2.backup` | גיבוי המסד בסוף השלב |
| `screens/` | צילומי המסך |

</div>
