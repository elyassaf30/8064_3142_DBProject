<div dir="rtl">

# הוראות כניסה והפעלה – שלב ה

[חזרה לדוח שלב ה](README.md)

האתר רץ בדוקר, ליד המסד ו-pgAdmin. לא צריך להתקין פייתון במחשב, רק Docker Desktop.

## 1. קובץ הסודות

בתיקייה הראשית של הפרויקט צריך קובץ `.env`, לפי התבנית `.env.example`. הקובץ לא נשמר בגיט. האתר משתמש באותו משתמש ובאותה סיסמה של המסד.

## 2. הפעלת המסד

פותחים טרמינל בתיקייה הראשית של הפרויקט ומריצים:

</div>

```
docker compose up -d db pgadmin
```

<div dir="rtl">

## 3. המסד של האתר

האתר עובד מול המסד `college_db`: המסד המשולב של שלב ג, עם התוכניות של שלב ד. משחזרים אותו מהגיבוי של שלב ד. במקום `<DB_USER_SECRET>` כותבים את שם המשתמש מקובץ `.env`:

</div>

```
docker cp "Stage D/backup4.backup" PostgreSQL_DB:/tmp/backup4.backup
docker exec PostgreSQL_DB createdb -U <DB_USER_SECRET> college_db
docker exec PostgreSQL_DB pg_restore -U <DB_USER_SECRET> -d college_db --no-owner --no-privileges /tmp/backup4.backup
```

<div dir="rtl">

כדי לחבר את האתר למסד בשם אחר, מוסיפים לקובץ `.env` את השורה `APP_DB_NAME=<שם המסד>`.

## 4. הפעלת האתר

</div>

```
docker compose up -d --build
```

<div dir="rtl">

בפעם הראשונה הדוקר בונה את הקונטיינר `welfareApp` ומתקין את Flask ואת psycopg2. זה לוקח כדקה. אחרי ההפעלה, ב-Docker Desktop צריכים לרוץ שלושה קונטיינרים: `PostgreSQL_DB`, `pgadminApp` ו-`welfareApp`.

## 5. כניסה לאתר

פותחים בדפדפן:

</div>

```
http://localhost:5000
```

<div dir="rtl">

מגיעים למסך הראשי, וממנו לכל המסכים. אין סיסמה: האתר רץ רק במחשב המקומי.

## 6. עבודה באתר

| מה עושים | איך | דוגמה |
|---:|---:|---:|
| צפייה וחיפוש | בוחרים מסך בתפריט, ואז טבלה ← `Open`. החיפוש עובד בכל העמודות | [צפייה](screens/03_list_names_not_ids.png)<br>[חיפוש](screens/04_search.png) |
| הוספה | בטבלה ← `Add`. מפתח זר בוחרים לפי השם: מקלידים כמה אותיות ובוחרים מהרשימה | [טופס](screens/05_add_form.png)<br>[תוצאה](screens/06_add_result.png) |
| עדכון | `Update` ← מקלידים את המפתח ← `Load record` ← משנים ← `Save`. אפשר גם ללחוץ על העיפרון בשורה | [טופס](screens/07_update_form.png)<br>[תוצאה](screens/08_update_result.png) |
| מחיקה | הפח בשורה, או `Delete` במסך העדכון, ומאשרים | [אישור](screens/09_delete_confirm.png)<br>[תוצאה](screens/10_delete_result.png) |
| שאילתות ותוכניות | `Reports & Programs` ← בוחרים כרטיס ← ממלאים פרמטרים ← `Run` | [המסך](screens/16_reports.png)<br>[הרצה](screens/21_procedure_run.png) |
| עברית | הכפתור `עברית` בפינה העליונה | [המסך בעברית](screens/23_hebrew.png) |

## 7. עצירה

</div>

```
docker compose stop
```

<div dir="rtl">

הנתונים נשמרים גם אחרי העצירה. **לא** להריץ `docker compose down -v`, כי הפקודה הזו מוחקת את המסד.

## 8. שינויים בקוד

התיקייה `Stage E/app` מחוברת לקונטיינר, והאתר רץ במצב פיתוח. לכן שינוי בקוד נקלט אוטומטית, ומספיק לרענן את הדפדפן. רק שינוי ב-`requirements.txt` או ב-`Dockerfile` מחייב להריץ שוב `docker compose up -d --build`.

</div>
