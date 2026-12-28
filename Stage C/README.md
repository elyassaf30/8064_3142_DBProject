<div dir="rtl">

# דוח שלב ג – אינטגרציה ומבטים

[חזרה לדף הראשי](../README.md)

## תוכן עניינים

1. [הקדמה](#הקדמה)
2. [DSD של האגף שקיבלנו](#dsd-של-האגף-שקיבלנו)
3. [הינדוס לאחור: מ-DSD ל-ERD](#הינדוס-לאחור-מ-dsd-ל-erd)
4. [ERD של האגף שקיבלנו](#erd-של-האגף-שקיבלנו)
5. [ERD משולב והחלטות האינטגרציה](#erd-משולב-והחלטות-האינטגרציה)
6. [תהליך האינטגרציה והפקודות](#תהליך-האינטגרציה-והפקודות)
7. [DSD אחרי האינטגרציה](#dsd-אחרי-האינטגרציה)
8. [בדיקת הנתונים](#בדיקת-הנתונים)
9. [השאילתות של שלב ב על המסד המשולב](#השאילתות-של-שלב-ב-על-המסד-המשולב)
10. [מבטים](#מבטים)
11. [גיבוי](#גיבוי)
12. [קבצי השלב](#קבצי-השלב)

## הקדמה

בשלב הזה קיבלנו גיבוי של מסד נתונים של אגף אחר במערכת האקדמיה, וחיברנו אותו למסד שלנו (אגף רווחת הסטודנט) כך שיהיה מסד משולב אחד.

- **מה קיבלנו:** קובץ גיבוי של PostgreSQL 18 בשם `collegeDB` ([backup_hr_unit.backup](backup_hr_unit.backup)). זה **אגף משאבי אנוש**: עובדי המכללה, המחלקות, קורסי ההשתלמות ושעון הנוכחות.
- **שיטת העבודה:** בנינו מהגיבוי DSD, ממנו ERD (הינדוס לאחור), ומשני ה-ERD בנינו ERD משולב. את האינטגרציה עשינו בדרך של **migration**: בנינו מערכת חדשה, `college_db`, עם הסכמה המשולבת, והעברנו אליה את כל הנתונים משתי המערכות המקוריות. שתי המערכות המקוריות לא השתנו.
- **נקודת המפגש בין האגפים:** שני האגפים מנהלים עובדים. אצלנו `STAFF_MEMBER` (אחראי מעונות וקופאים), ואצלם `employee` (סגל מנהלי וסגל אקדמי). אלה אותה ישות בעולם האמיתי, עובד של המכללה, ולכן איחדנו אותן.

הטבלאות שקיבלנו:

| טבלה | שורות | מה היא מתארת |
|---|---|---|
| employee | 1,000 | עובד: שם, תעודת זהות, תאריך קליטה, שכר בסיס, מחלקה, סוג עובד |
| administrativestaff | 500 | עובד מנהלי: מספר משרד, דרג ניהולי |
| academicstaff | 500 | איש סגל אקדמי: תחום מחקר, מעמד קביעות |
| department | 500 | מחלקה: שם ותקציב |
| trainingcourse | 500 | קורס השתלמות: שם הקורס והגוף שמעביר אותו |
| employee_training | 15,284 | השתלמות שעובד סיים, עם תאריך סיום |
| attendancerecord | 19,465 | יום עבודה של עובד: שעת כניסה ושעת יציאה |

## DSD של האגף שקיבלנו

שחזרנו את הגיבוי למסד נפרד (`other_db`) ויצרנו ממנו תרשים ב-pgAdmin (לחיצה ימנית על המסד ← ERD For Database).

<img src="DSD%26ERD/hr_DSD.png" alt="DSD של אגף משאבי אנוש" width="800">

## הינדוס לאחור: מ-DSD ל-ERD

### האלגוריתם

הינדוס לאחור הוא הכיוון ההפוך של המעבר מ-ERD לסכמה. כשבונים סכמה מ-ERD, כל צורה בתרשים הופכת לחלק בסכמה לפי כלל קבוע: ישות הופכת לטבלה, תכונה לעמודה, וקשר לטבלה או למפתח זר. לכן אפשר להסתכל על כל טבלה, לזהות לפי המפתחות שלה איזה כלל יצר אותה, ולשחזר את הצורה המקורית.

**קלט:** רשימת הטבלאות, ולכל טבלה: העמודות, המפתח הראשי (PK), המפתחות הזרים (FK), אילוצי `UNIQUE` ו-`NOT NULL`.

**פלט:** ERD: ישויות, תכונות, קשרים ויחסי ריבוי.

1. **מוצאים את ה-FK של כל טבלה** ומסמנים לכל FK אם הוא חלק מהמפתח הראשי או לא.
2. **מסווגים כל טבלה לפי המפתח הראשי שלה** (הכלל הראשון שמתאים קובע):

| # | מה רואים בטבלה | מה זה ב-ERD |
|---|---|---|
| א | ה-PK הוא **רק** FK אחד, לטבלה אחרת | **תת-ישות (ISA)** של הטבלה שה-FK מצביע עליה |
| ב | ה-PK מורכב **רק** מ-FKs לשתי טבלאות או יותר (אפשר שיהיה בו גם שדה שמבחין בין חזרות, כמו תאריך) | **קשר רבים-לרבים** בין הטבלאות שה-FKs מצביעים עליהן. שאר העמודות הן תכונות של הקשר |
| ג | ה-PK מורכב מ-FK אחד **ועוד** עמודה משלו | **ישות חלשה**. העמודה הנוספת היא המפתח החלקי, וה-FK הוא קשר מזהה לישות החזקה |
| ד | ה-PK לא כולל FK | **ישות חזקה**. עמודות ה-PK הן המפתח שלה |

3. **ה-FKs שלא נמצאים במפתח הראשי:** כל FK כזה הוא **קשר 1:N**. הטבלה שמחזיקה את ה-FK היא צד ה-N.
   - אם יש על ה-FK `UNIQUE`, זה קשר **1:1**.
   - אם ה-FK הוא `NOT NULL`, ההשתתפות של צד ה-N **מלאה** (מינימום 1). אחרת היא חלקית (מינימום 0).
   - בצד ה-1 ההשתתפות חלקית (מינימום 0), אלא אם הנתונים מראים שלכל שורה יש לפחות שורה אחת שמצביעה עליה.
4. **שאר העמודות** (לא PK ולא FK) הן **תכונות** של הישות או של הקשר שנמצאו בשלבים הקודמים.
5. **עמודה שמחלקת לסוגים** (למשל `employeetype` עם `CHECK IN ('Administrative','Academic')`) כשיש גם טבלאות ISA: זו תכונה שמבחינה בין תתי-הישויות. בודקים בנתונים אם כל שורה נמצאת בדיוק בתת-ישות אחת. אם כן, ההתמחות היא **מלאה וזרה** (total, disjoint).
6. **שמות הקשרים** לא נשמרים בסכמה. נותנים להם שם לפי המשמעות (פועל).

### הפעלת האלגוריתם על הטבלאות שקיבלנו

| טבלה | PK | FK | כלל | תוצאה ב-ERD |
|---|---|---|---|---|
| department | departmentid | – | ד | ישות חזקה DEPARTMENT |
| trainingcourse | courseid | – | ד | ישות חזקה TRAININGCOURSE |
| employee | employeeid | departmentid ← department (NOT NULL) | ד + 3 | ישות חזקה EMPLOYEE, וקשר works_in: לכל עובד מחלקה אחת בדיוק (1,1), ולמחלקה 0 עד N עובדים (ב-18 מחלקות אין עובדים) |
| administrativestaff | employeeid | employeeid ← employee | א | תת-ישות ADMINISTRATIVESTAFF של EMPLOYEE |
| academicstaff | employeeid | employeeid ← employee | א | תת-ישות ACADEMICSTAFF של EMPLOYEE |
| attendancerecord | (employeeid, recordid) | employeeid ← employee | ג | ישות חלשה ATTENDANCERECORD עם מפתח חלקי recordid, וקשר מזהה has_attendance |
| employee_training | (employeeid, courseid, completiondate) | employeeid ← employee, courseid ← trainingcourse | ב | קשר רבים-לרבים completed בין EMPLOYEE ל-TRAININGCOURSE, עם התכונה completiondate. התאריך נמצא במפתח, ולכן עובד יכול לעשות את אותו קורס יותר מפעם אחת |

**כלל 5 על `employeetype`:** בדקנו שכל אחד מ-1,000 העובדים נמצא בדיוק באחת משתי טבלאות התת-ישות (500 + 500, אין חפיפה ואין עובד בלי סוג). לכן ההתמחות מלאה וזרה.

## ERD של האגף שקיבלנו

הקובץ: [hr_ERD.erdplus](DSD%26ERD/hr_ERD.erdplus) (נפתח ב-ERDPlus). תתי-הישויות מצוירות כמו ב-ERD שלנו משלב א: ישות חלשה עם קשר מזהה ISA.

<img src="DSD%26ERD/hr_ERD.png" alt="ERD של אגף משאבי אנוש" width="800">

## ERD משולב והחלטות האינטגרציה

הקובץ: [integrated_ERD.erdplus](DSD%26ERD/integrated_ERD.erdplus). הוא נבנה על בסיס ה-ERD שלנו משלב א, כך שכל החלק של רווחת הסטודנט נשאר כמו שהיה. החלק של משאבי אנוש נוסף למעלה ומימין, סביב `STAFF_MEMBER`.

<img src="DSD%26ERD/integrated_ERD.png" alt="ERD משולב" width="800">

### ההחלטות

| # | החלטה | הסבר |
|---|---|---|
| 1 | **שמות בסגנון אחד** | אצלם השמות היו צמודים (`employeeid`, `trainingcourse`), ואצלנו עם קו תחתון (`staff_id`). שינינו את השמות שלהם לסגנון שלנו (`staff_id`, `training_course`). השמות שלנו לא השתנו, ולכן השאילתות משלב ב לא נפגעו |
| 2 | **STAFF_MEMBER ו-EMPLOYEE הן ישות אחת** | שתיהן מתארות עובד של המכללה. במערכת החדשה יש טבלה אחת, `STAFF_MEMBER`, עם העמודות של שתיהן, וכל העובדים משתי המערכות עוברים אליה. בחרנו בשם שלנו כי אצלנו 4 טבלאות תלויות בה, ישירות או דרך תתי-הישויות (`DORM_MANAGER`, `CASHIER`, `BUILDING`, `MEAL_PURCHASE`), וכל השאילתות משלב ב משתמשות בשם הזה. אצלם רק 4 טבלאות מצביעות על `employee`, ובמערכת החדשה הן מצביעות על `STAFF_MEMBER` |
| 3 | **התנגשות מספרי עובד** | אצלנו מספרי העובדים הם 1–1201, ואצלם 1–1000, כך שאותו מספר שייך לשני אנשים שונים. הוספנו 2000 לכל מספר עובד שלהם (2001–3000). בדקנו שמדובר באנשים שונים: אין אף שם מלא שמופיע בשתי הקבוצות |
| 4 | **מחלקה ושכר לעובדים שלנו** | אצלם לכל עובד יש מחלקה ושכר (חובה). הוספנו מחלקה חדשה "Student Welfare" (מספר 601) ושייכנו אליה את כל 1,101 העובדים שלנו. האגף שלנו לא שמר שכר, ולכן קבענו שכר לפי תפקיד וותק: אחראי מעונות 12,000 ש"ח ועוד 250 ש"ח לכל שנת ותק, קופאי 7,500 ש"ח ועוד 150 ש"ח לכל שנת ותק. בלי שכר, העובדים שלנו לא היו נכנסים לחישובי השכר של HR |
| 5 | **טלפון ותעודת זהות לא חובה** | אצלנו טלפון היה חובה ואין תעודת זהות. אצלם יש תעודת זהות (חובה) ואין טלפון. במסד המשולב שתיהן לא חובה, אבל נשארו ייחודיות (`UNIQUE`). את השדות האלה השארנו ריקים ולא השלמנו, כי טלפון ותעודת זהות הם פרטים אישיים אמיתיים, ואי אפשר לחשב אותם כמו שחישבנו שכר |
| 6 | **אילוץ השמות** | אצלנו שם היה מורכב מאותיות בלבד. ל-500 עובדים שלהם יש שמות כמו "Employee Test501". שינינו את האילוץ לאותיות וספרות, כדי לא לאבד את הנתונים שלהם, ועדיין לחסום תווים לא חוקיים. הרחבנו גם את אורך השם מ-30 ל-50 תווים, כמו אצלם |
| 7 | **העמודה `employeetype` לא עברה** | הסוג של כל עובד ידוע ממילא מטבלת התת-ישות שלו, ושמירה כפולה של אותו מידע יכולה לצאת לא עקבית. במקומה, ישות-העל `STAFF_MEMBER` מקבלת עכשיו ארבע תתי-ישויות: אחראי מעונות, קופאי, עובד מנהלי ואיש סגל אקדמי. ההתמחות נשארת זרה: אף עובד לא נמצא ביותר מתת-ישות אחת |
| 8 | **הקשרים שלהם עוברים לישות המאוחדת** | נוכחות, השתלמויות ותתי-הישויות שלהם מצביעים עכשיו על `STAFF_MEMBER`. מעכשיו אפשר לרשום נוכחות והשתלמויות גם לאחראי מעונות ולקופאים |
| 9 | **STUDENT לא אוחד** | באגף משאבי אנוש אין סטודנטים, ולכן `STUDENT` נשארה כמו שהייתה |

## תהליך האינטגרציה והפקודות

### הדרך שבחרנו: migration
מבין שלוש דרכי האינטגרציה, עשינו **migration**: בנינו מערכת **חדשה**, המסד `college_db`, עם הסכמה המשולבת, והעברנו אליה את כל הנתונים משתי המערכות המקוריות.

- **שתי המערכות המקוריות לא השתנו.** `welfare_db` (שלנו, במצב של סוף שלב ב) ו-`hr_db` (משאבי אנוש, כמו שקיבלנו) נשארו בדיוק כמו שהיו. אפשר לחזור אליהן בכל רגע.
- **הנתונים נקראים דרך `postgres_fdw`.** מתוך `college_db` מתחברים לשתי המערכות, וכל טבלה שלהן מופיעה כ-foreign table. משם מעבירים את הנתונים עם `INSERT ... SELECT`, ובזמן ההעברה עושים את השינויים שהוחלטו: שמות, מספרי עובד, מחלקה ושכר.
- **בסוף ההעברה החיבור נמחק.** `college_db` עומד בפני עצמו ולא תלוי במערכות הישנות.

כל הפקודות נמצאות ב-[Integrate.sql](Integrate.sql). כל הקובץ רץ כטרנזקציה אחת (`BEGIN ... COMMIT`): אם שלב אחד נכשל, שום דבר לא נוצר.

**שלב 0 – שלושה מסדים.** משחזרים כל גיבוי מקורי למסד משלו, ויוצרים מסד ריק למערכת החדשה:

</div>

```
docker cp "Stage B/backup2.backup"        PostgreSQL_DB:/tmp/ours.backup
docker cp "Stage C/backup_hr_unit.backup" PostgreSQL_DB:/tmp/hr.backup
docker exec PostgreSQL_DB createdb   -U <user> welfare_db
docker exec PostgreSQL_DB pg_restore -U <user> -d welfare_db --no-owner --no-privileges /tmp/ours.backup
docker exec PostgreSQL_DB createdb   -U <user> hr_db
docker exec PostgreSQL_DB pg_restore -U <user> -d hr_db      --no-owner --no-privileges /tmp/hr.backup
docker exec PostgreSQL_DB createdb   -U <user> college_db
```

<div dir="rtl">

את `Integrate.sql` מריצים כשמחוברים ל-`college_db`.

**שלב 1 – חיבור לשתי המערכות המקוריות.** יוצרים שרת `postgres_fdw` לכל מערכת, ומייבאים את הטבלאות שלה לסכמה נפרדת: `src_welfare` לטבלאות שלנו, ו-`src_hr` לטבלאות של משאבי אנוש:

</div>

```sql
CREATE EXTENSION IF NOT EXISTS postgres_fdw;

CREATE SERVER src_hr_server FOREIGN DATA WRAPPER postgres_fdw
  OPTIONS (host 'localhost', port '5432', dbname 'hr_db');

CREATE SCHEMA src_hr;
IMPORT FOREIGN SCHEMA public FROM SERVER src_hr_server INTO src_hr;
```

<div dir="rtl">

**שלב 2 – הסכמה המשולבת.** `CREATE TABLE` לכל 19 הטבלאות של ה-ERD המשולב:
- **הטבלאות שלנו** נבנות בדיוק כמו בסוף שלב ב, כולל האילוצים והאינדקסים שהוספנו בשלב ב.
- **הטבלאות של משאבי אנוש** מקבלות את סגנון השמות שלנו (החלטה 1) ושומרות על כל האילוצים שלהן.
- **`staff_member` היא ישות-העל המאוחדת** (החלטות 2, 5, 6):

</div>

```sql
CREATE TABLE staff_member
(
  staff_id       INT            NOT NULL,
  first_name     VARCHAR(50)    NOT NULL,
  last_name      VARCHAR(50)    NOT NULL,
  phone          VARCHAR(10),
  hire_date      DATE           NOT NULL,
  id_number      VARCHAR(9),
  base_salary    NUMERIC(10,2)  NOT NULL,
  department_id  INT            NOT NULL,
  CONSTRAINT pk_staff_member        PRIMARY KEY (staff_id),
  CONSTRAINT uq_staff_phone         UNIQUE (phone),
  CONSTRAINT uq_staff_id_number     UNIQUE (id_number),
  CONSTRAINT fk_staff_department    FOREIGN KEY (department_id)
      REFERENCES department (department_id) ON DELETE RESTRICT,
  CONSTRAINT chk_staff_first_name   CHECK (first_name ~ '^[[:alnum:]]+([ ''-][[:alnum:]]+)*$'),
  CONSTRAINT chk_staff_last_name    CHECK (last_name  ~ '^[[:alnum:]]+([ ''-][[:alnum:]]+)*$'),
  CONSTRAINT chk_staff_id_number    CHECK (id_number ~ '^[0-9]{9}$'),
  CONSTRAINT chk_staff_salary       CHECK (base_salary >= 5000)
  -- + the other checks of our STAFF_MEMBER (id, phone, hire date)
);
```

<div dir="rtl">

**שלב 3 – העברת הנתונים.** `INSERT ... SELECT` מה-foreign tables לטבלאות החדשות, טבלאות-אב לפני טבלאות-בן. `staff_member` מתמלאת משני מקורות:
- **העובדים שלנו** שומרים על המספרים שלהם (1–1201). הם מקבלים את המחלקה החדשה, Student Welfare (מספר 601), ושכר לפי תפקיד וותק (החלטה 4).
- **העובדים של משאבי אנוש** עוברים עם המספר שלהם ועוד 2000 (החלטה 3). העמודה `employeetype` לא עוברת (החלטה 7). כל טבלה של HR שמצביעה על עובד (תתי-הישויות, נוכחות, השתלמויות) עוברת עם אותה תוספת של 2000, כך שהקשרים נשמרים.

</div>

```sql
INSERT INTO staff_member (staff_id, first_name, last_name, phone, hire_date,
                          id_number, base_salary, department_id)
SELECT employeeid + 2000, firstname, lastname, NULL, hiredate,
       id_number, basesalary, departmentid
FROM src_hr.employee;

INSERT INTO attendance_record (staff_id, record_id, work_date, clock_in_time, clock_out_time)
SELECT employeeid + 2000, recordid, workdate, clockintime, clockouttime
FROM src_hr.attendancerecord;
```

<div dir="rtl">

**שלב 4 – בדיקה שלא אבד כלום.** בלוק `DO` משווה, לכל אחת מ-19 הטבלאות, את מספר השורות במערכת החדשה למספר השורות במקור. אם יש הבדל אפילו בטבלה אחת, הבלוק זורק שגיאה וכל ה-migration מתבטל.

**שלב 5 – ניתוק מהמערכות הישנות.** מוחקים את ה-foreign tables, את השרתים ואת ההרחבה `postgres_fdw`. מעכשיו `college_db` היא מערכת עצמאית:

</div>

```sql
DROP SCHEMA src_welfare CASCADE;
DROP SCHEMA src_hr      CASCADE;
DROP SERVER src_welfare_server CASCADE;
DROP SERVER src_hr_server      CASCADE;
DROP EXTENSION postgres_fdw;
```

<div dir="rtl">

## DSD אחרי האינטגרציה

התרשים גדול, ולכן צילמנו אותו בשני חלקים.

**חלק 1 – העובדים:** `staff_member` ומה שמחובר אליו: המחלקות, ההשתלמויות, הנוכחות ותתי-הישויות (עובד מנהלי, איש סגל אקדמי, אחראי מעונות).

<img src="DSD%26ERD/integrated_DSD_01.png" alt="DSD אחרי האינטגרציה – חלק 1" width="800">

**חלק 2 – רווחת הסטודנט:** הקופאים, המעונות, חדר האוכל, חדר הכושר ושיעורי העזר.

<img src="DSD%26ERD/integrated_DSD_02.png" alt="DSD אחרי האינטגרציה – חלק 2" width="800">

## בדיקת הנתונים

בסוף [Integrate.sql](Integrate.sql) יש שתי שאילתות בדיקה על `college_db`. בכל 19 הטבלאות יש נתונים, משני האגפים, וכל מספר זהה למספר השורות במקור:

| טבלה | שורות | מקור |
|---|---|---|
| staff_member | 2,101 | שלנו (1,101) + שלהם (1,000) |
| dorm_manager | 500 | שלנו |
| cashier | 601 | שלנו |
| administrative_staff | 500 | שלהם |
| academic_staff | 500 | שלהם |
| department | 501 | שלהם (500) + Student Welfare |
| training_course | 500 | שלהם |
| employee_training | 15,284 | שלהם |
| attendance_record | 19,465 | שלהם |
| student | 3,000 | שלנו |
| building | 500 | שלנו |
| room | 2,986 | שלנו |
| assigned_to | 5,297 | שלנו |
| gym_membership | 844 | שלנו |
| tutoring_session | 5,000 | שלנו |
| menu_category | 500 | שלנו |
| menu_item | 1,000 | שלנו |
| meal_purchase | 30,000 | שלנו |
| includes | 75,000 | שלנו |

כל עובד שייך לתפקיד אחד בדיוק, ואין עובד בלי תפקיד:

</div>

| role | staff | first_id | last_id | avg_salary |
|---|---|---|---|---|
| Dorm manager | 500 | 1 | 500 | 15,928.00 |
| Cashier | 601 | 501 | 1201 | 9,941.43 |
| Administrative | 500 | 2001 | 2750 | 20,742.11 |
| Academic | 500 | 2251 | 3000 | 21,815.11 |

<div dir="rtl">

הרצת שאילתת הבדיקה ב-pgAdmin:

<img src="screens/integrate_run.png" alt="הרצת שאילתת הבדיקה" width="600">

## השאילתות של שלב ב על המסד המשולב

הרצנו את כל [Queries.sql](../Stage%20B/Queries.sql) של שלב ב על המערכת החדשה (`college_db`), בתוך טרנזקציה שבסופה `ROLLBACK`, כדי שפקודות ה-UPDATE וה-DELETE לא ישנו את הנתונים.

| | תוצאה |
|---|---|
| 8 שאילתות ה-SELECT (כולל שתי הצורות של שאילתות 1, 3, 4, 5) | כולן רצות בלי שגיאות |
| שאילתות "לפני / אחרי" שליד כל עדכון, מחיקה ותיקון | כולן רצות בלי שגיאות |
| 3 פקודות ה-UPDATE | רצות בלי שגיאות |
| מחיקה 2 ומחיקה 3 (ארכיון) | רצות בלי שגיאות |
| **מחיקה 1 – עובדים בלי תפקיד** | **רצה, אבל מוחקת עכשיו את כל 1,000 העובדים של משאבי אנוש** |
| **שאילתה 1 – סיכום צוות לפי תפקיד** | **רצה, אבל מציגה את העובדים של משאבי אנוש כ"בלי תפקיד"** |
| תיקון 1 (הוספת הקופאי 1201) | שתי פקודות ה-INSERT נכשלות, וזה צפוי: הקופאי כבר קיים מאז שלב ב, ועכשיו יש גם עמודות חובה חדשות (שכר, מחלקה). פקודת ה-UPDATE שאחריהן רצה ומעדכנת 0 שורות, כי הנתונים כבר תוקנו |
| תיקון 2 (שיבוצים של סטודנטים מתחת לגיל 16) | רץ בלי שגיאות ומוחק 0 שורות, כי הנתונים כבר תוקנו בשלב ב |

**למה מחיקה 1 ושאילתה 1 השתנו:** בשלב ב היו לעובד רק שני תפקידים, ו"בלי תפקיד" הוגדר כ"לא אחראי מעונות ולא קופאי". אחרי האינטגרציה יש ארבעה תפקידים. עדכנו את שתי הפקודות כך שיבדקו את כל ארבעת התפקידים ([QueriesCheck.sql](QueriesCheck.sql)). אחרי העדכון שאילתה 1 מציגה את ארבעת התפקידים, ומחיקה 1 מוצאת 0 עובדים בלי תפקיד ולא מוחקת כלום:

</div>

```sql
DELETE FROM STAFF_MEMBER s
WHERE NOT EXISTS (SELECT 1 FROM DORM_MANAGER         d  WHERE d.staff_id  = s.staff_id)
  AND NOT EXISTS (SELECT 1 FROM CASHIER              c  WHERE c.staff_id  = s.staff_id)
  AND NOT EXISTS (SELECT 1 FROM administrative_staff ad WHERE ad.staff_id = s.staff_id)
  AND NOT EXISTS (SELECT 1 FROM academic_staff       ac WHERE ac.staff_id = s.staff_id);
-- DELETE 0
```

<div dir="rtl">

## מבטים

כל הפקודות נמצאות ב-[Views.sql](Views.sql).

### מבט 1 – `v_student_housing` (אגף רווחת הסטודנט)

**תיאור:** שורה לכל שיבוץ במעונות: הסטודנט והטלפון שלו, הבניין, הקמפוס, החדר, הקומה, תקופת השיבוץ, שכר הדירה, ואחראי המעונות של הבניין עם הטלפון שלו. המבט מחבר 5 טבלאות: `ASSIGNED_TO`, `STUDENT`, `ROOM`, `BUILDING`, `STAFF_MEMBER`.

**הצורך העסקי:** כמעט כל שאלה של אגף המעונות ("מי גר בבניין?", "כמה גובים בקמפוס?", "למי מתקשרים כשיש תקלה?") דורשת לחבר את אותן 5 טבלאות. המבט חוסך את החיבור הזה בכל פעם, ונותן לעובדי המעונות תמונה אחת ברורה בלי שיצטרכו להכיר את מבנה הטבלאות.

</div>

```sql
CREATE OR REPLACE VIEW v_student_housing AS
SELECT a.student_id,
       st.first_name || ' ' || st.last_name   AS student_name,
       st.phone                               AS student_phone,
       b.building_id,
       b.building_name,
       b.campus,
       a.room_number,
       r.floor,
       r.capacity                             AS room_capacity,
       a.start_date,
       a.end_date,
       a.monthly_rent,
       b.manager_id,
       m.first_name || ' ' || m.last_name     AS manager_name,
       m.phone                                AS manager_phone
FROM ASSIGNED_TO  a
JOIN STUDENT      st ON st.student_id = a.student_id
JOIN ROOM         r  ON r.building_id = a.building_id
                    AND r.room_number = a.room_number
JOIN BUILDING     b  ON b.building_id = a.building_id
JOIN STAFF_MEMBER m  ON m.staff_id    = b.manager_id;

SELECT * FROM v_student_housing ORDER BY student_id, start_date LIMIT 10;
```

| student_id | student_name | student_phone | building_id | building_name | campus | room_number | floor | room_capacity | start_date | end_date | monthly_rent | manager_id | manager_name | manager_phone |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 100001 | Neta Hoffman | 0551804767 | 23 | Tavor 4 | Beer Sheva | 601 | 6 | 3 | 2022-10-01 | 2023-07-31 | 1970.00 | 23 | Oren Paz | 0555271957 |
| 100001 | Neta Hoffman | 0551804767 | 342 | Snir 24 | Rehovot | 102 | 1 | 4 | 2024-10-01 | 2025-07-31 | 2300.00 | 342 | Dina Klein | 0572719991 |
| 100001 | Neta Hoffman | 0551804767 | 429 | Brosh 16 | Beer Sheva | 2 | 0 | 4 | 2025-10-01 | 2026-07-31 | 2620.00 | 429 | Hila David | 0502314594 |
| 100002 | Dina Friedman | 0503012770 | 300 | Irus 22 | Rehovot | 701 | 7 | 4 | 2022-10-01 | 2023-07-31 | 3150.00 | 300 | Michal Weiss | 0573946427 |
| 100002 | Dina Friedman | 0503012770 | 212 | Hadas 3 | Haifa Carmel | 1 | 0 | 4 | 2023-10-01 | 2024-07-31 | 2520.00 | 212 | Tomer Oz | 0573669571 |
| 100002 | Dina Friedman | 0503012770 | 143 | Carmel 20 | Lev Campus | 1 | 0 | 2 | 2025-10-01 | 2026-07-31 | 2510.00 | 143 | Daniel Lerner | 0500086085 |
| 100003 | Efrat Bar-Lev | 0543502347 | 38 | Arbel 13 | Mount Scopus | 701 | 7 | 1 | 2024-10-01 | 2025-07-31 | 2160.00 | 38 | Talia Eliyahu | 0587674700 |
| 100004 | Asaf Nachum | 0522197676 | 47 | Dan 28 | Ein Kerem | 601 | 6 | 3 | 2022-10-01 | 2023-07-31 | 1800.00 | 47 | Meir Vaknin | 0501521428 |
| 100004 | Asaf Nachum | 0522197676 | 320 | Rimon 16 | Lev Campus | 106 | 1 | 4 | 2024-10-01 | 2025-07-31 | 1720.00 | 320 | Galit Stern | 0544220771 |
| 100005 | Itai Tal | 0589936286 | 202 | Narkis 2 | Haifa Carmel | 202 | 2 | 4 | 2023-10-01 | 2024-07-31 | 2240.00 | 202 | Dov Regev | 0552908563 |

<div dir="rtl">

#### שאילתה 1.1 – שכר דירה ותפוסה לפי קמפוס

כמה סטודנטים גרים בכל קמפוס בתאריך הייחוס (1.12.2025, כמו בשלב ב), בכמה בניינים, מה שכר הדירה הממוצע, המינימלי והמקסימלי, וכמה כסף הקמפוס מכניס בחודש. כך האגף יכול להשוות בין קמפוסים ולתכנן מחירים.

</div>

```sql
SELECT campus,
       COUNT(*)                          AS residents,
       COUNT(DISTINCT building_id)       AS buildings_in_use,
       ROUND(AVG(monthly_rent), 2)       AS avg_rent,
       MIN(monthly_rent)                 AS min_rent,
       MAX(monthly_rent)                 AS max_rent,
       SUM(monthly_rent)                 AS monthly_income
FROM v_student_housing
WHERE DATE '2025-12-01' >= start_date
  AND DATE '2025-12-01' <  end_date
GROUP BY campus
ORDER BY monthly_income DESC;
```

| campus | residents | buildings_in_use | avg_rent | min_rent | max_rent | monthly_income |
|---|---|---|---|---|---|---|
| Beer Sheva | 175 | 50 | 2233.65 | 1150.00 | 3400.00 | 390889.00 |
| Haifa Carmel | 158 | 52 | 2205.99 | 1100.00 | 3390.00 | 348547.00 |
| Mount Scopus | 154 | 55 | 2190.68 | 1102.00 | 3390.00 | 337365.00 |
| Lev Campus | 139 | 42 | 2269.53 | 1110.00 | 3400.00 | 315465.00 |
| Rehovot | 142 | 47 | 2210.20 | 1100.00 | 3390.00 | 313849.00 |
| Tal Campus | 140 | 48 | 2220.89 | 1120.00 | 3390.00 | 310924.00 |
| Ramat Aviv | 126 | 41 | 2277.63 | 1100.00 | 3380.00 | 286981.00 |
| Ariel | 111 | 41 | 2230.00 | 1100.00 | 3340.00 | 247530.00 |
| Givat Ram | 102 | 35 | 2320.79 | 1100.00 | 3400.00 | 236721.00 |
| Ein Kerem | 103 | 39 | 2192.20 | 1110.00 | 3320.00 | 225797.00 |

<div dir="rtl">

#### שאילתה 1.2 – אחראי המעונות העמוסים ביותר

10 אחראי המעונות שאחראים על הכי הרבה דיירים בתאריך הייחוס, עם הטלפון שלהם ושכר הדירה שנגבה בבניינים שלהם. האגף משתמש ברשימה כדי להחליט לאן לשלוח עזרה.

</div>

```sql
SELECT manager_id,
       manager_name,
       manager_phone,
       COUNT(DISTINCT building_id)       AS buildings,
       COUNT(*)                          AS residents,
       SUM(monthly_rent)                 AS monthly_rent_collected
FROM v_student_housing
WHERE DATE '2025-12-01' >= start_date
  AND DATE '2025-12-01' <  end_date
GROUP BY manager_id, manager_name, manager_phone
ORDER BY residents DESC, manager_id
LIMIT 10;
```

| manager_id | manager_name | manager_phone | buildings | residents | monthly_rent_collected |
|---|---|---|---|---|---|
| 97 | Binyamin Gross | 0588212741 | 1 | 10 | 24050.00 |
| 14 | Ayelet Gefen | 0504025425 | 1 | 8 | 15820.00 |
| 219 | Naama Katz | 0537136260 | 1 | 8 | 13930.00 |
| 245 | Efrat Kedar | 0573881154 | 1 | 8 | 18830.00 |
| 499 | Tomer Kaplan | 0525835100 | 1 | 8 | 16050.00 |
| 53 | Shira Ofer | 0557137754 | 1 | 7 | 14170.00 |
| 103 | Gidon Raz | 0558577633 | 1 | 7 | 13739.00 |
| 239 | Noam Golan | 0542015037 | 1 | 7 | 15780.00 |
| 262 | Yehuda Ben-Shimon | 0554705543 | 1 | 7 | 17410.00 |
| 271 | Yehuda Dahan | 0502224963 | 1 | 7 | 14270.00 |

<div dir="rtl">

### מבט 2 – `v_employee_profile` (אגף משאבי אנוש)

**תיאור:** שורה לכל עובד במכללה, גם עובדי משאבי אנוש וגם עובדי רווחת הסטודנט. בכל שורה: המחלקה, סוג העובד (מתוך ארבע תתי-הישויות), הוותק, שכר הבסיס, כמה השתלמויות העובד סיים ומתי הייתה האחרונה, כמה ימי עבודה נרשמו לו, וממוצע שעות העבודה ביום. המבט מחבר את `STAFF_MEMBER`, `department`, ארבע טבלאות התפקיד, `employee_training` ו-`attendance_record`. את ההשתלמויות והנוכחות מסכמים לפני החיבור, כדי שכל עובד יופיע בשורה אחת בלבד.

**הצורך העסקי:** משאבי אנוש צריכים "כרטיס עובד" אחד שמרכז שכר, השתלמויות ונוכחות. לפני האינטגרציה הכרטיס הזה כיסה רק את העובדים שלהם. עכשיו הוא כולל גם את 1,101 העובדים של רווחת הסטודנט, ש-HR לא ראו קודם.

</div>

```sql
CREATE OR REPLACE VIEW v_employee_profile AS
SELECT s.staff_id,
       s.first_name || ' ' || s.last_name                   AS full_name,
       d.department_id,
       d.department_name,
       CASE
         WHEN ac.staff_id IS NOT NULL THEN 'Academic'
         WHEN ad.staff_id IS NOT NULL THEN 'Administrative'
         WHEN dm.staff_id IS NOT NULL THEN 'Dorm manager'
         WHEN c.staff_id  IS NOT NULL THEN 'Cashier'
       END                                                  AS staff_type,
       s.hire_date,
       EXTRACT(YEAR FROM age(CURRENT_DATE, s.hire_date))::int AS seniority_years,
       s.base_salary,
       COALESCE(t.trainings, 0)                             AS trainings_completed,
       t.last_training                                      AS last_training_date,
       COALESCE(w.days_worked, 0)                           AS days_worked,
       w.avg_hours_per_day
FROM STAFF_MEMBER s
JOIN department d               ON d.department_id = s.department_id
LEFT JOIN academic_staff       ac ON ac.staff_id = s.staff_id
LEFT JOIN administrative_staff ad ON ad.staff_id = s.staff_id
LEFT JOIN DORM_MANAGER         dm ON dm.staff_id = s.staff_id
LEFT JOIN CASHIER              c  ON c.staff_id  = s.staff_id
LEFT JOIN (SELECT staff_id,
                  COUNT(*)             AS trainings,
                  MAX(completion_date) AS last_training
           FROM employee_training
           GROUP BY staff_id) t ON t.staff_id = s.staff_id
LEFT JOIN (SELECT staff_id,
                  COUNT(*) AS days_worked,
                  ROUND(AVG(EXTRACT(EPOCH FROM (clock_out_time - clock_in_time)) / 3600), 2)
                           AS avg_hours_per_day
           FROM attendance_record
           GROUP BY staff_id) w ON w.staff_id = s.staff_id;

-- every 250th staff member, so all four staff types appear
SELECT * FROM v_employee_profile WHERE staff_id % 250 = 1 ORDER BY staff_id LIMIT 10;
```

| staff_id | full_name | department_id | department_name | staff_type | hire_date | seniority_years | base_salary | trainings_completed | last_training_date | days_worked | avg_hours_per_day |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Eliya Weiss | 601 | Student Welfare | Dorm manager | 1996-12-29 | 29 | 19250.00 | 0 | | 0 | |
| 251 | Hadas Lerner | 601 | Student Welfare | Dorm manager | 1995-12-12 | 31 | 19750.00 | 0 | | 0 | |
| 501 | Roi Sharon | 601 | Student Welfare | Cashier | 2000-09-26 | 26 | 11400.00 | 0 | | 0 | |
| 751 | Efrat Mizrahi | 601 | Student Welfare | Cashier | 2017-05-07 | 9 | 8850.00 | 0 | | 0 | |
| 1001 | Dov Nachum | 601 | Student Welfare | Cashier | 2004-09-02 | 22 | 10800.00 | 0 | | 0 | |
| 2001 | Mary Hughes | 107 | Finance & Accounting | Administrative | 2021-05-24 | 5 | 39267.15 | 29 | 2026-10-13 | 40 | 8.64 |
| 2251 | Linda Nelson | 105 | Transportation & Logistics Management | Academic | 2017-07-31 | 9 | 12563.00 | 38 | 2026-09-27 | 38 | 8.53 |
| 2501 | Employee Test501 | 101 | Software Engineering | Administrative | 2021-05-16 | 5 | 12090.00 | 0 | | 0 | |
| 2751 | Employee Test751 | 351 | Simulated Department 351 | Academic | 2022-01-21 | 4 | 16590.00 | 0 | | 0 | |

<div dir="rtl">

#### שאילתה 2.1 – שכר והשתלמויות לפי סוג עובד

השוואה בין ארבעת סוגי העובדים שיש עכשיו במערכת אחת: כמה עובדים, ותק ממוצע, שכר ממוצע, עלות שכר חודשית, השתלמויות בממוצע ושעות עבודה ביום. לפני האינטגרציה אי אפשר היה להשוות את העובדים של רווחת הסטודנט לשאר עובדי המכללה.

</div>

```sql
SELECT staff_type,
       COUNT(*)                                   AS employees,
       ROUND(AVG(seniority_years), 1)             AS avg_seniority,
       ROUND(AVG(base_salary), 2)                 AS avg_salary,
       SUM(base_salary)                           AS monthly_payroll,
       ROUND(AVG(trainings_completed), 1)         AS avg_trainings,
       ROUND(AVG(avg_hours_per_day), 2)           AS avg_daily_hours
FROM v_employee_profile
GROUP BY staff_type
ORDER BY monthly_payroll DESC;
```

| staff_type | employees | avg_seniority | avg_salary | monthly_payroll | avg_trainings | avg_daily_hours |
|---|---|---|---|---|---|---|
| Academic | 500 | 5.6 | 21815.11 | 10907556.71 | 15.2 | 8.49 |
| Administrative | 500 | 6.0 | 20742.11 | 10371056.03 | 15.4 | 8.50 |
| Dorm manager | 500 | 15.7 | 15928.00 | 7964000.00 | 0.0 | |
| Cashier | 601 | 16.3 | 9941.43 | 5974800.00 | 0.0 | |

<div dir="rtl">

**מה רואים:** לעובדי רווחת הסטודנט יש הרבה יותר ותק, אבל אין להם אף השתלמות ואין להם רישום נוכחות. זה הגיוני, כי המערכת של האגף שלנו לא שמרה את המידע הזה. עכשיו הוא נמצא במערכת אחת, ו-HR יכולים לטפל בזה.

#### שאילתה 2.2 – מחלקות שצריכות השתלמויות

המחלקות עם הכי הרבה עובדים שלא עשו השתלמות בשנתיים האחרונות או מעולם. HR משתמשים ברשימה כדי לתכנן את סבב הקורסים הבא.

</div>

```sql
SELECT department_name,
       COUNT(*)                                             AS employees,
       COUNT(*) FILTER (WHERE last_training_date IS NULL
                           OR last_training_date < CURRENT_DATE - INTERVAL '2 years')
                                                            AS need_training,
       ROUND(100.0 * COUNT(*) FILTER (WHERE last_training_date IS NULL
                           OR last_training_date < CURRENT_DATE - INTERVAL '2 years')
             / COUNT(*), 1)                                 AS need_training_pct
FROM v_employee_profile
GROUP BY department_name
HAVING COUNT(*) FILTER (WHERE last_training_date IS NULL
                           OR last_training_date < CURRENT_DATE - INTERVAL '2 years') > 0
ORDER BY need_training DESC, department_name
LIMIT 10;
```

| department_name | employees | need_training | need_training_pct |
|---|---|---|---|
| Student Welfare | 1101 | 1101 | 100.0 |
| Computer Science | 32 | 2 | 6.3 |
| Electrical Engineering & Electronics | 53 | 2 | 3.8 |
| Finance & Accounting | 34 | 2 | 5.9 |
| Human Resources | 53 | 2 | 3.8 |
| Industrial Engineering & Management | 38 | 2 | 5.3 |
| Legal & Regulatory Compliance | 42 | 2 | 4.8 |
| Operations, Security & Maintenance | 57 | 2 | 3.5 |
| Quality Assurance & Assessment | 45 | 2 | 4.4 |
| Research & Development Authority | 33 | 2 | 6.1 |

<div dir="rtl">

**מה רואים:** המחלקה החדשה, Student Welfare, נמצאת בראש הרשימה: אף אחד מ-1,101 העובדים שלה לא עשה השתלמות. את המסקנה הזו אפשר לקבל רק אחרי האינטגרציה, כי קודם HR לא ראו את העובדים של רווחת הסטודנט בכלל. בכל שאר המחלקות יש לכל היותר 2 עובדים בלי השתלמות.

בנתונים שקיבלנו יש גם 500 עובדי בדיקה ("Employee Test...") שאין להם השתלמויות בכלל. הם מפוזרים ב-482 מחלקות, רובן בשם "Simulated Department", עם עובד אחד או שניים בכל מחלקה, ולכן הם לא מופיעים בראש הרשימה.

## גיבוי

גיבוי של המערכת החדשה, `college_db`, כולל המבטים: [backup3.backup](backup3.backup). בדקנו שהוא משוחזר בלי שגיאות למסד ריק: 19 טבלאות, שני המבטים, ואין בו שום חיבור למערכות הישנות.

</div>

```
docker exec PostgreSQL_DB pg_dump -U <user> -d college_db -Fc --no-owner --no-privileges -f /tmp/backup3.backup
docker cp PostgreSQL_DB:/tmp/backup3.backup "Stage C/backup3.backup"
```

<div dir="rtl">

## קבצי השלב

| קובץ | תוכן |
|---|---|
| [backup_hr_unit.backup](backup_hr_unit.backup) | הגיבוי שקיבלנו (אגף משאבי אנוש) |
| [DSD&ERD/hr_DSD.png](DSD%26ERD/hr_DSD.png) | DSD של האגף שקיבלנו |
| [DSD&ERD/hr_ERD.erdplus](DSD%26ERD/hr_ERD.erdplus), [DSD&ERD/hr_ERD.png](DSD%26ERD/hr_ERD.png) | ERD של האגף שקיבלנו |
| [DSD&ERD/integrated_ERD.erdplus](DSD%26ERD/integrated_ERD.erdplus), [DSD&ERD/integrated_ERD.png](DSD%26ERD/integrated_ERD.png) | ERD משולב |
| [DSD&ERD/integrated_DSD_01.png](DSD%26ERD/integrated_DSD_01.png), [DSD&ERD/integrated_DSD_02.png](DSD%26ERD/integrated_DSD_02.png) | DSD אחרי האינטגרציה (שני חלקים) |
| [screens/integrate_run.png](screens/integrate_run.png) | הרצת שאילתת הבדיקה אחרי האינטגרציה |
| [Integrate.sql](Integrate.sql) | ה-migration: יצירת הטבלאות של המערכת החדשה והעברת הנתונים משתי המערכות |
| [Views.sql](Views.sql) | המבטים והשאילתות עליהם |
| [QueriesCheck.sql](QueriesCheck.sql) | שאילתות משלב ב שעודכנו אחרי האינטגרציה |
| [backup3.backup](backup3.backup) | גיבוי המערכת החדשה (`college_db`) |

</div>
