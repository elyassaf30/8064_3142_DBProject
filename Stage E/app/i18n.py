"""
Texts of the screens in English and Hebrew.
t(key) returns the text in the language the user chose (English by default).
The data itself (names of students, buildings...) stays as it is in the database.
"""

TEXTS = {
    # ----- general -----
    "app_name":        ("Student Welfare", "רווחת הסטודנט"),
    "app_sub":         ("College administration system", "מערכת ניהול של המכללה"),
    "home":            ("Home", "ראשי"),
    "dorms":           ("Dormitories", "מעונות"),
    "dining":          ("Dining Hall", "חדר אוכל"),
    "students":        ("Students", "סטודנטים"),
    "staff":           ("Staff & HR", "צוות ומשאבי אנוש"),
    "reports":         ("Reports & Programs", "דוחות ותוכניות"),
    "dorms_desc":      ("Buildings, rooms and room assignments", "בניינים, חדרים ושיבוצים"),
    "dining_desc":     ("Menu, purchases and items in each purchase", "תפריט, רכישות ופריטים בכל רכישה"),
    "students_desc":   ("Students, gym memberships and tutoring", "סטודנטים, מנויי כושר ושיעורי עזר"),
    "staff_desc":      ("Employees, roles, departments, training and attendance",
                        "עובדים, תפקידים, מחלקות, השתלמויות ונוכחות"),
    "reports_desc":    ("Queries from Stage B and programs from Stage D",
                        "שאילתות משלב ב ותוכניות משלב ד"),
    "language":        ("עברית", "English"),
    "footer":          ("Mini project in databases · Group 8", "מיני פרויקט בבסיסי נתונים · קבוצה 8"),
    "rows":            ("records", "רשומות"),
    "tables":          ("tables", "טבלאות"),
    "open":            ("Open", "פתיחה"),
    "welcome":         ("Student Welfare Management System", "מערכת לניהול רווחת הסטודנט"),
    "welcome_text":    ("View, add, update and delete college records, and run reports.",
                        "צפייה, הוספה, עדכון ומחיקה של נתוני המכללה, והפקת דוחות."),
    "db_error":        ("Cannot connect to the database", "אין חיבור למסד הנתונים"),

    # ----- dashboard -----
    "stat_students":   ("Students", "סטודנטים"),
    "stat_staff":      ("Staff members", "אנשי צוות"),
    "stat_buildings":  ("Buildings", "בניינים"),
    "stat_rooms":      ("Rooms", "חדרים"),
    "stat_purchases":  ("Meal purchases", "רכישות בחדר האוכל"),
    "stat_items":      ("Menu items", "מנות בתפריט"),
    "fullest":         ("Fullest buildings on 01/12/2025", "הבניינים המלאים ביותר ב-01/12/2025"),
    "top_items":       ("Best-selling menu items", "המנות הנמכרות ביותר"),

    # ----- table screens -----
    "search":          ("Search", "חיפוש"),
    "search_ph":       ("Search in all columns...", "חיפוש בכל העמודות..."),
    "clear":           ("Clear", "ניקוי"),
    "add":             ("Add", "הוספה"),
    "update":          ("Update", "עדכון"),
    "delete":          ("Delete", "מחיקה"),
    "save":            ("Save", "שמירה"),
    "cancel":          ("Cancel", "ביטול"),
    "load":            ("Load record", "הבאת הרשומה"),
    "actions":         ("Actions", "פעולות"),
    "back":            ("Back", "חזרה"),
    "prev":            ("Previous", "הקודם"),
    "next":            ("Next", "הבא"),
    "page":            ("Page", "עמוד"),
    "first":           ("First page", "עמוד ראשון"),
    "last":            ("Last page", "עמוד אחרון"),
    "go_to_page":      ("Go to page", "מעבר לעמוד"),
    "of":              ("of", "מתוך"),
    "no_rows":         ("No records found.", "לא נמצאו רשומות."),
    "new_record":      ("New record", "רשומה חדשה"),
    "edit_record":     ("Update record", "עדכון רשומה"),
    "enter_key":       ("Enter the key of the record. The other fields will be loaded.",
                        "הקלידו את המפתח של הרשומה, ושאר השדות ייטענו."),
    "pick_hint":       ("Type a name and pick from the list", "הקלידו שם ובחרו מהרשימה"),
    "confirm_delete":  ("Delete this record?", "למחוק את הרשומה?"),
    "saved":           ("The record was saved.", "הרשומה נשמרה."),
    "updated":         ("The record was updated.", "הרשומה עודכנה."),
    "deleted":         ("The record was deleted.", "הרשומה נמחקה."),
    "not_found":       ("No record with this key.", "אין רשומה עם המפתח הזה."),
    "readonly_note":   ("This table is filled automatically by the trigger trg_salary_change "
                        "whenever a salary changes. To add a row, update the salary of a staff member.",
                        "הטבלה מתמלאת אוטומטית על ידי הטריגר trg_salary_change בכל שינוי שכר. "
                        "כדי להוסיף שורה, מעדכנים שכר של איש צוות."),
    "auto_note":       ("Filled automatically", "מתמלא אוטומטית"),
    "yes":             ("Yes", "כן"),
    "no":              ("No", "לא"),
    "key":             ("Key", "מפתח"),
    "all_key":         ("All the columns of this table are its key, so there is nothing else to update. "
                        "To change a row, delete it and add a new one.",
                        "כל העמודות בטבלה הזו הן המפתח שלה, ולכן אין מה לעדכן. "
                        "כדי לשנות שורה, מוחקים אותה ומוסיפים חדשה."),
    "found":           ("found", "נמצאו"),

    # ----- reports -----
    "queries":         ("Queries (Stage B)", "שאילתות (שלב ב)"),
    "programs":        ("Functions and procedures (Stage D)", "פונקציות ופרוצדורות (שלב ד)"),
    "views":           ("Views (Stage C)", "מבטים (שלב ג)"),
    "run":             ("Run", "הרצה"),
    "result":          ("Result", "תוצאה"),
    "messages":        ("Messages from the database", "הודעות מהמסד"),
    "returned":        ("Returned value", "הערך שהוחזר"),
    "see_effect":      ("See the effect in the table", "לראות את השינוי בטבלה"),
    "shown_first":     ("Showing the first {n} records", "מוצגות {n} הרשומות הראשונות"),
    "ran_ok":          ("Ran successfully.", "ההרצה הצליחה."),
    "params":          ("Parameters", "פרמטרים"),
}

# Names of tables
TABLE_NAMES = {
    "building": ("Buildings", "בניינים"),
    "room": ("Rooms", "חדרים"),
    "assigned_to": ("Room assignments", "שיבוצים לחדרים"),
    "menu_category": ("Menu categories", "קטגוריות בתפריט"),
    "menu_item": ("Menu items", "מנות"),
    "meal_purchase": ("Meal purchases", "רכישות"),
    "includes": ("Items in purchases", "פריטים ברכישות"),
    "student": ("Students", "סטודנטים"),
    "gym_membership": ("Gym memberships", "מנויי כושר"),
    "tutoring_session": ("Tutoring sessions", "שיעורי עזר"),
    "staff_member": ("Staff members", "אנשי צוות"),
    "dorm_manager": ("Dorm managers", "אחראי מעונות"),
    "cashier": ("Cashiers", "קופאים"),
    "administrative_staff": ("Administrative staff", "עובדים מנהליים"),
    "academic_staff": ("Academic staff", "סגל אקדמי"),
    "department": ("Departments", "מחלקות"),
    "training_course": ("Training courses", "קורסי השתלמות"),
    "employee_training": ("Employee training", "השתלמויות של עובדים"),
    "attendance_record": ("Attendance", "נוכחות"),
    "salary_history": ("Salary history", "היסטוריית שכר"),
}

# Names of columns. A foreign key is shown by the name it points to.
COLUMN_NAMES = {
    "building_id": ("Building", "בניין"),
    "building_name": ("Building name", "שם הבניין"),
    "campus": ("Campus", "קמפוס"),
    "num_floors": ("Floors", "קומות"),
    "manager_id": ("Dorm manager", "אחראי מעונות"),
    "room_number": ("Room", "חדר"),
    "floor": ("Floor", "קומה"),
    "capacity": ("Beds", "מיטות"),
    "student_id": ("Student", "סטודנט"),
    "start_date": ("Start date", "תאריך התחלה"),
    "end_date": ("End date", "תאריך סיום"),
    "monthly_rent": ("Monthly rent (₪)", "שכר דירה חודשי (₪)"),
    "category_id": ("Category", "קטגוריה"),
    "category_name": ("Category name", "שם הקטגוריה"),
    "item_id": ("Menu item", "מנה"),
    "item_name": ("Item name", "שם המנה"),
    "price": ("Price (₪)", "מחיר (₪)"),
    "is_vegetarian": ("Vegetarian", "צמחוני"),
    "purchase_id": ("Purchase", "רכישה"),
    "purchase_date": ("Purchase date", "תאריך הרכישה"),
    "payment_method": ("Payment method", "אמצעי תשלום"),
    "cashier_id": ("Cashier", "קופאי"),
    "quantity": ("Quantity", "כמות"),
    "first_name": ("First name", "שם פרטי"),
    "last_name": ("Last name", "שם משפחה"),
    "phone": ("Phone", "טלפון"),
    "email": ("Email", "אימייל"),
    "birth_date": ("Birth date", "תאריך לידה"),
    "membership_id": ("Membership no.", "מספר מנוי"),
    "session_id": ("Session no.", "מספר שיעור"),
    "course_name": ("Course", "קורס"),
    "session_date": ("Date", "תאריך"),
    "hours": ("Hours", "שעות"),
    "tutor_id": ("Tutor", "מורה"),
    "tutee_id": ("Student taught", "תלמיד"),
    "staff_id": ("Staff member", "איש צוות"),
    "id_number": ("ID number", "תעודת זהות"),
    "hire_date": ("Hire date", "תאריך קליטה"),
    "base_salary": ("Base salary (₪)", "שכר בסיס (₪)"),
    "department_id": ("Department", "מחלקה"),
    "last_raise_date": ("Last raise", "העלאה אחרונה"),
    "emergency_phone": ("Emergency phone", "טלפון חירום"),
    "register_number": ("Register", "קופה"),
    "shift": ("Shift", "משמרת"),
    "office_number": ("Office", "משרד"),
    "management_level": ("Management level", "דרג ניהולי"),
    "research_field": ("Research field", "תחום מחקר"),
    "tenure_status": ("Tenure", "קביעות"),
    "department_name": ("Department name", "שם המחלקה"),
    "budget": ("Budget (₪)", "תקציב (₪)"),
    "course_id": ("Course", "קורס"),
    "provider_name": ("Provider", "גוף מפעיל"),
    "completion_date": ("Completion date", "תאריך סיום"),
    "record_id": ("Record no.", "מספר רשומה"),
    "work_date": ("Work date", "תאריך עבודה"),
    "clock_in_time": ("Clock in", "כניסה"),
    "clock_out_time": ("Clock out", "יציאה"),
    "history_id": ("No.", "מספר"),
    "change_date": ("Change date", "תאריך השינוי"),
    "old_salary": ("Old salary (₪)", "שכר קודם (₪)"),
    "new_salary": ("New salary (₪)", "שכר חדש (₪)"),
    "reason": ("Reason", "סיבה"),
}

# In the primary key of the table itself, the id is a real attribute, not a pointer.
KEY_NAMES = {
    "building_id": ("Building no.", "מספר בניין"),
    "student_id": ("Student no.", "מספר סטודנט"),
    "staff_id": ("Staff no.", "מספר עובד"),
    "category_id": ("Category no.", "מספר קטגוריה"),
    "item_id": ("Item no.", "מספר מנה"),
    "purchase_id": ("Purchase no.", "מספר רכישה"),
    "department_id": ("Department no.", "מספר מחלקה"),
    "course_id": ("Course no.", "מספר קורס"),
}


# Columns that appear in the results of the queries, views and programs
REPORT_COLUMNS = {
    "year": ("Year", "שנה"), "month": ("Month", "חודש"),
    "purchases": ("Purchases", "רכישות"), "revenue": ("Revenue (₪)", "הכנסות (₪)"),
    "avg_per_purchase": ("Average purchase (₪)", "רכישה ממוצעת (₪)"),
    "avg_purchase": ("Average purchase (₪)", "רכישה ממוצעת (₪)"),
    "manager": ("Dorm manager", "אחראי מעונות"), "manager_name": ("Dorm manager", "אחראי מעונות"),
    "manager_phone": ("Manager phone", "טלפון האחראי"),
    "total_beds": ("Beds", "מיטות"), "residents": ("Residents", "דיירים"),
    "occupancy_pct": ("Occupancy (%)", "תפוסה (%)"),
    "cashier": ("Cashier", "קופאי"), "purchase_year": ("Year", "שנה"),
    "age": ("Age", "גיל"), "last_building": ("Last building", "בניין אחרון"),
    "last_room": ("Last room", "חדר אחרון"), "dorm_until": ("Dorm until", "במעונות עד"),
    "gym_until": ("Gym until", "מנוי כושר עד"),
    "sessions_as_student": ("Lessons taken", "שיעורים כתלמיד"),
    "sessions_as_tutor": ("Lessons given", "שיעורים כמורה"),
    "tutor": ("Tutor", "מורה"), "sessions": ("Lessons", "שיעורים"), "total_hours": ("Total hours", "סך השעות"),
    "students": ("Students", "תלמידים"), "courses": ("Courses", "קורסים"), "last_session": ("Last lesson", "שיעור אחרון"),
    "full_name": ("Full name", "שם מלא"), "staff_type": ("Role", "תפקיד"),
    "last_training_date": ("Last training", "השתלמות אחרונה"),
    "years_since_training": ("Years since training", "שנים מההשתלמות"),
    "raise_percent": ("Raise (%)", "העלאה (%)"), "employee": ("Employee", "עובד"),
    "student_name": ("Student", "סטודנט"), "student_phone": ("Student phone", "טלפון הסטודנט"),
    "room_capacity": ("Beds in room", "מיטות בחדר"), "seniority_years": ("Seniority (years)", "ותק (שנים)"),
    "trainings_completed": ("Trainings", "השתלמויות"), "days_worked": ("Days worked", "ימי עבודה"),
    "avg_hours_per_day": ("Hours per day", "שעות ביום"),
}


def report_column(name, lang):
    """Header of a result column: a known name, or the technical name made readable."""
    for table in (KEY_NAMES, REPORT_COLUMNS, COLUMN_NAMES):
        if name in table:
            return pick(table[name], lang)
    return name.replace("_", " ").capitalize()


def pick(pair, lang):
    return pair[1] if lang == "he" else pair[0]


def text(key, lang):
    return pick(TEXTS.get(key, (key, key)), lang)


def table_name(table, lang):
    return pick(TABLE_NAMES.get(table, (table, table)), lang)


def column_name(column, lang, is_own_key=False):
    if is_own_key and column in KEY_NAMES:
        return pick(KEY_NAMES[column], lang)
    return pick(COLUMN_NAMES.get(column, (column, column)), lang)
