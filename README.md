<div dir="rtl">

# מערכת ניהול – אגף רווחת הסטודנט (Welfare)

מיני פרויקט בבסיסי נתונים · מכון לב · סמסטר א תשפ"ז

**מגישים:** עקיבא כוכב, אליסף אוקנין · **קבוצה:** 8
**המערכת:** אקדמיה · **היחידה הנבחרת:** אגף רווחת הסטודנט

## תוכן עניינים

1. [מבוא](#מבוא)
2. [מסכי המערכת](#מסכי-המערכת)
3. [שלבי הפרויקט](#שלבי-הפרויקט)
4. [הרצת מסד הנתונים והאתר](#הרצת-מסד-הנתונים-והאתר)

דוחות השלבים:
- [דוח שלב א – עיצוב, בנייה, אכלוס נתונים וגיבוי](Stage%20A/README.md)
- [דוח שלב ב – שאילתות ואילוצים](Stage%20B/README.md)
- [דוח שלב ג – אינטגרציה ומבטים](Stage%20C/README.md)
- [דוח שלב ד – תכנות](Stage%20D/README.md)
- [דוח שלב ה – ממשק גרפי](Stage%20E/README.md)

## מבוא

**מטרת המערכת:** לנהל את השירותים שאגף רווחת הסטודנט נותן לסטודנטים: מעונות, חדר אוכל, חדר כושר ושיעורי עזר.

**מאפיינים עיקריים:**
- שיבוץ סטודנטים לחדרים במעונות ומעקב אחרי התפוסה בכל בניין.
- רישום רכישות בחדר האוכל, לפי מנות, קופאים ואמצעי תשלום.
- מעקב אחרי מנויים לחדר הכושר.
- תיעוד שיעורי עזר בין סטודנטים (גם המורה וגם התלמיד הם סטודנטים).

האפיון המלא נמצא בקובץ [אפיון מערכת.md](%D7%90%D7%A4%D7%99%D7%95%D7%9F%20%D7%9E%D7%A2%D7%A8%D7%9B%D7%AA.md).

<img src="Stage%20A/welfare_ERD.png" alt="ERD" width="800">

## מסכי המערכת

אב הטיפוס נבנה ב-Google AI Studio:
https://ai.studio/apps/9d5f3995-79eb-4a04-adef-a010a644c196

**מסך ראשי** – סיכום מספרים, תפוסת בניינים, רכישות ושיעורי עזר אחרונים
<img src="screens/1_home.png" width="800">

**מעונות** – בניינים, חדרים ושיבוץ סטודנטים
<img src="screens/2_dormitories.png" width="800">

**חדר אוכל** – התפריט, רישום רכישה ורשימת הרכישות
<img src="screens/3_dining_hall_top.png" width="800">
<img src="screens/3_dining_hall_bottom.png" width="800">

**סטודנטים** – חיפוש סטודנט וכרטיס סטודנט
<img src="screens/4_students_top.png" width="800">
<img src="screens/4_students_bottom.png" width="800">

## שלבי הפרויקט

| שלב | נושא | דוח |
|---|---|---|
| א | עיצוב, בנייה, אכלוס נתונים וגיבוי | [Stage A](Stage%20A/README.md) |
| ב | שאילתות ואילוצים | [Stage B](Stage%20B/README.md) |
| ג | אינטגרציה ומבטים (עם אגף משאבי אנוש) | [Stage C](Stage%20C/README.md) |
| ד | תכנות (פונקציות, פרוצדורות וטריגרים ב-PL/pgSQL) | [Stage D](Stage%20D/README.md) |
| ה | ממשק גרפי (אתר ב-Python ו-Flask) | [Stage E](Stage%20E/README.md) |

## הרצת מסד הנתונים והאתר

הכול רץ בדוקר: PostgreSQL, pgAdmin והאתר של שלב ה.

1. ליצור בתיקייה הראשית קובץ `.env` לפי התבנית `.env.example` (הקובץ לא נשמר בגיט):

</div>

```
DB_USER_SECRET=...
DB_PASSWORD_SECRET=...
DB_NAME_SECRET=...
PGADMIN_EMAIL=...
PGADMIN_PASSWORD=...
```

<div dir="rtl">

2. להריץ:

</div>

```
docker compose up -d
```

<div dir="rtl">

בהרצה הראשונה דוקר יוצר את הטבלאות ומכניס את נתוני שלב א מתוך הקבצים `createTables.sql` ו-`insertTables.sql` שבתיקייה "Stage A".
pgAdmin זמין בכתובת `http://localhost:8080`.

3. כדי לקבל את המסד במצב העדכני (המסד המשולב, עם התוכניות של שלב ד), משחזרים את הגיבוי של השלב האחרון:

</div>

```
docker cp "Stage D/backup4.backup" PostgreSQL_DB:/tmp/backup4.backup
docker exec PostgreSQL_DB createdb -U <DB_USER_SECRET> college_db
docker exec PostgreSQL_DB pg_restore -U <DB_USER_SECRET> -d college_db --no-owner --no-privileges /tmp/backup4.backup
```

<div dir="rtl">

4. האתר של שלב ה עובד מול המסד `college_db`. מפעילים אותו ופותחים בדפדפן את `http://localhost:5000` (הוראות מלאות: [Instructions.md](Stage%20E/Instructions.md)):

</div>

```
docker compose up -d --build
```
