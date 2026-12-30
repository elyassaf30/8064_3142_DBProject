"""
The queries from Stage B and the programs from Stage D that the Reports screen runs.
Parameters are typed by the user and passed safely (never pasted into the SQL).
"""

# ---------------------------------------------------------------------------
# Stage B queries (all of them run on the integrated database of Stage C)
# ---------------------------------------------------------------------------
QUERIES = [
    {
        "id": "q2",
        "title": ('Dining hall revenue by month and payment method', 'הכנסות חדר האוכל לפי חודש ואמצעי תשלום'),
        "tag": ('Query 2 · Stage B', 'שאילתה 2 · שלב ב'),
        "code": None,
        "params": [],
        "sql": """
SELECT EXTRACT(YEAR  FROM p.purchase_date)::int AS year,
       EXTRACT(MONTH FROM p.purchase_date)::int AS month,
       p.payment_method,
       COUNT(DISTINCT p.purchase_id)            AS purchases,
       SUM(i.quantity * m.price)                AS revenue,
       ROUND(SUM(i.quantity * m.price) / COUNT(DISTINCT p.purchase_id), 2) AS avg_per_purchase
FROM meal_purchase p
JOIN includes  i ON i.purchase_id = p.purchase_id
JOIN menu_item m ON m.item_id     = i.item_id
GROUP BY 1, 2, 3
ORDER BY year DESC, month DESC, revenue DESC""",
    },
    {
        "id": "q3",
        "title": ('Occupancy of each building on a date', 'תפוסה בכל בניין בתאריך מסוים'),
        "tag": ('Query 3 · Stage B', 'שאילתה 3 · שלב ב'),
        "code": None,
        "params": [{"name": "ref_date", "type": "date", "default": "2025-12-01",
                    "label": ("Date", "תאריך")}],
        "sql": """
SELECT b.building_name,
       b.campus,
       s.first_name || ' ' || s.last_name                        AS manager,
       r.total_beds,
       COALESCE(o.residents, 0)                                  AS residents,
       ROUND(100.0 * COALESCE(o.residents, 0) / r.total_beds, 1) AS occupancy_pct
FROM building b
JOIN staff_member s ON s.staff_id = b.manager_id
JOIN (SELECT building_id, SUM(capacity) AS total_beds
      FROM room GROUP BY building_id) r ON r.building_id = b.building_id
LEFT JOIN (SELECT building_id, COUNT(*) AS residents
           FROM assigned_to
           WHERE %(ref_date)s >= start_date AND %(ref_date)s < end_date
           GROUP BY building_id) o ON o.building_id = b.building_id
ORDER BY occupancy_pct DESC, b.building_name""",
    },
    {
        "id": "q4",
        "title": ('Empty rooms on a date', 'חדרים פנויים בתאריך מסוים'),
        "tag": ('Query 4 · Stage B', 'שאילתה 4 · שלב ב'),
        "code": None,
        "params": [{"name": "ref_date", "type": "date", "default": "2025-12-01",
                    "label": ("Date", "תאריך")}],
        "sql": """
SELECT b.building_name, b.campus, r.room_number, r.floor, r.capacity
FROM room r
JOIN building b ON b.building_id = r.building_id
WHERE NOT EXISTS (SELECT 1 FROM assigned_to a
                  WHERE a.building_id = r.building_id
                    AND a.room_number = r.room_number
                    AND %(ref_date)s >= a.start_date
                    AND %(ref_date)s <  a.end_date)
ORDER BY b.campus, b.building_name, r.room_number""",
    },
    {
        "id": "q6",
        "title": ('Cashier performance by year', 'ביצועי קופאים לפי שנה'),
        "tag": ('Query 6 · Stage B', 'שאילתה 6 · שלב ב'),
        "code": None,
        "params": [],
        "sql": """
SELECT s.first_name || ' ' || s.last_name AS cashier,
       c.shift,
       c.register_number,
       t.purchase_year,
       COUNT(*)               AS purchases,
       SUM(t.total)           AS revenue,
       ROUND(AVG(t.total), 2) AS avg_purchase
FROM (SELECT p.purchase_id, p.cashier_id,
             EXTRACT(YEAR FROM p.purchase_date)::int AS purchase_year,
             SUM(i.quantity * m.price)               AS total
      FROM meal_purchase p
      JOIN includes  i ON i.purchase_id = p.purchase_id
      JOIN menu_item m ON m.item_id     = i.item_id
      GROUP BY p.purchase_id, p.cashier_id, purchase_year) t
JOIN cashier      c ON c.staff_id = t.cashier_id
JOIN staff_member s ON s.staff_id = c.staff_id
GROUP BY s.staff_id, s.first_name, s.last_name, c.shift, c.register_number, t.purchase_year
ORDER BY t.purchase_year DESC, revenue DESC""",
    },
    {
        "id": "q7",
        "title": ('Student card (search by last name)', 'כרטיס סטודנט (חיפוש לפי שם משפחה)'),
        "tag": ('Query 7 · Stage B', 'שאילתה 7 · שלב ב'),
        "code": None,
        "params": [{"name": "last_name", "type": "text", "default": "Hoff",
                    "label": ("Last name starts with", "שם משפחה מתחיל ב")}],
        "sql": """
SELECT s.first_name, s.last_name, s.email,
       EXTRACT(YEAR FROM age(CURRENT_DATE, s.birth_date))::int AS age,
       la.building_name AS last_building,
       la.room_number   AS last_room,
       la.end_date      AS dorm_until,
       lg.end_date      AS gym_until,
       (SELECT COUNT(*) FROM tutoring_session t WHERE t.tutee_id = s.student_id) AS sessions_as_student,
       (SELECT COUNT(*) FROM tutoring_session t WHERE t.tutor_id = s.student_id) AS sessions_as_tutor
FROM student s
LEFT JOIN LATERAL (SELECT b.building_name, a.room_number, a.end_date
                   FROM assigned_to a JOIN building b ON b.building_id = a.building_id
                   WHERE a.student_id = s.student_id
                   ORDER BY a.start_date DESC LIMIT 1) la ON TRUE
LEFT JOIN LATERAL (SELECT g.end_date FROM gym_membership g
                   WHERE g.student_id = s.student_id
                   ORDER BY g.start_date DESC LIMIT 1) lg ON TRUE
WHERE s.last_name ILIKE %(last_name)s || '%%'
ORDER BY s.last_name, s.first_name""",
    },
    {
        "id": "q8",
        "title": ('Tutors who taught more than the average tutor', 'מורים שלימדו יותר מהמורה הממוצע'),
        "tag": ('Query 8 · Stage B', 'שאילתה 8 · שלב ב'),
        "code": None,
        "params": [],
        "sql": """
SELECT s.first_name || ' ' || s.last_name AS tutor,
       COUNT(*)                     AS sessions,
       SUM(t.hours)                 AS total_hours,
       COUNT(DISTINCT t.tutee_id)   AS students,
       COUNT(DISTINCT t.course_name) AS courses,
       MAX(t.session_date)          AS last_session
FROM tutoring_session t
JOIN student s ON s.student_id = t.tutor_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING SUM(t.hours) > (SELECT AVG(x.h) FROM (SELECT SUM(hours) AS h
                                              FROM tutoring_session GROUP BY tutor_id) x)
ORDER BY total_hours DESC, tutor""",
    },
]

# ---------------------------------------------------------------------------
# Stage C views
# ---------------------------------------------------------------------------
VIEWS = [
    {
        "id": "v1",
        "title": ('Students and their rooms', 'סטודנטים והחדרים שלהם'),
        "tag": ('View · Stage C', 'מבט · שלב ג'),
        "code": 'v_student_housing',
        "params": [],
        "sql": "SELECT * FROM v_student_housing ORDER BY start_date DESC",
    },
    {
        "id": "v2",
        "title": ('Employee profile (one row per employee)', 'פרופיל עובד (שורה לכל עובד)'),
        "tag": ('View · Stage C', 'מבט · שלב ג'),
        "code": 'v_employee_profile',
        "params": [],
        "sql": "SELECT * FROM v_employee_profile ORDER BY staff_id",
    },
]

# ---------------------------------------------------------------------------
# Stage D programs
#   kind: "refcursor" - a function that returns a ref cursor (read inside a transaction)
#         "function"  - a function that returns a value
#         "procedure" - CALL, changes the database
#   effect: the table to open afterwards to see the change
# ---------------------------------------------------------------------------
PROGRAMS = [
    {
        "id": "fn_training_gap_report",
        "kind": "refcursor",
        "title": ('Who in a department needs training', 'מי במחלקה צריך השתלמות'),
        "tag": ('Function · Stage D', 'פונקציה · שלב ד'),
        "code": 'fn_training_gap_report',
        "desc": ("Returns a ref cursor of the employees who had no training in the last years.",
                 "מחזירה סמן (Ref Cursor) של העובדים שלא עשו השתלמות בשנים האחרונות."),
        "params": [
            {"name": "department", "type": "ref", "ref": "department", "default": "601",
             "label": ("Department", "מחלקה")},
            {"name": "years", "type": "int", "default": "2", "label": ("Years", "שנים")},
        ],
        "sql": "SELECT fn_training_gap_report(%(department)s, %(years)s)",
        "effect": None,
    },
    {
        "id": "fn_manager_bonus_pct",
        "kind": "function",
        "title": ('Raise of a dorm manager by occupancy', 'ההעלאה של אחראי מעונות לפי התפוסה'),
        "tag": ('Function · Stage D', 'פונקציה · שלב ד'),
        "code": 'fn_manager_bonus_pct',
        "desc": ("Computes the raise (percent) of a dorm manager from the occupancy of their buildings.",
                 "מחשבת את אחוז ההעלאה של אחראי מעונות לפי התפוסה בבניינים שלו."),
        "params": [
            {"name": "manager", "type": "ref", "ref": "dorm_manager", "default": "38",
             "label": ("Dorm manager", "אחראי מעונות")},
            {"name": "on_date", "type": "date", "default": "2025-12-01", "label": ("Date", "תאריך")},
        ],
        "sql": "SELECT fn_manager_bonus_pct(%(manager)s, %(on_date)s) AS raise_percent",
        "effect": None,
    },
    {
        "id": "pr_assign_training",
        "kind": "procedure",
        "title": ('Register a department to a training course', 'רישום מחלקה לקורס השתלמות'),
        "tag": ('Procedure · Stage D', 'פרוצדורה · שלב ד'),
        "code": 'pr_assign_training',
        "desc": ("Registers the employees who waited longest, up to the number of seats. "
                 "The rest go to the waiting list.",
                 "רושמת את העובדים שמחכים הכי הרבה זמן, עד מספר המקומות. השאר ברשימת המתנה."),
        "params": [
            {"name": "department", "type": "ref", "ref": "department", "default": "601",
             "label": ("Department", "מחלקה")},
            {"name": "course", "type": "ref", "ref": "course", "default": "203",
             "label": ("Course", "קורס")},
            {"name": "course_date", "type": "date", "default": "", "label": ("Course date", "תאריך הקורס")},
            {"name": "years", "type": "int", "default": "2", "label": ("Years", "שנים")},
            {"name": "seats", "type": "int", "default": "100", "label": ("Seats", "מקומות")},
        ],
        "sql": "CALL pr_assign_training(%(department)s, %(course)s, %(course_date)s, %(years)s, %(seats)s)",
        "effect": "employee_training",
        "after_sql": """
SELECT s.first_name || ' ' || s.last_name AS employee, c.course_name, t.completion_date
FROM employee_training t
JOIN staff_member s    ON s.staff_id = t.staff_id
JOIN training_course c ON c.course_id = t.course_id
WHERE s.department_id = %(department)s AND t.course_id = %(course)s AND t.completion_date = %(course_date)s
ORDER BY employee""",
    },
    {
        "id": "pr_dorm_manager_raises",
        "kind": "procedure",
        "title": ('Yearly raise for dorm managers', 'העלאה שנתית לאחראי מעונות'),
        "tag": ('Procedure · Stage D', 'פרוצדורה · שלב ד'),
        "code": 'pr_dorm_manager_raises',
        "desc": ("Gives every dorm manager the raise earned by occupancy (once a year). "
                 "The trigger writes every change to the salary history.",
                 "נותנת לכל אחראי מעונות את ההעלאה לפי התפוסה (פעם בשנה). "
                 "הטריגר רושם כל שינוי בהיסטוריית השכר."),
        "params": [
            {"name": "on_date", "type": "date", "default": "2025-12-01", "label": ("Occupancy date", "תאריך התפוסה")},
        ],
        "sql": "CALL pr_dorm_manager_raises(%(on_date)s)",
        "effect": "salary_history",
        "after_sql": """
SELECT s.first_name || ' ' || s.last_name AS manager, h.change_date, h.old_salary, h.new_salary, h.reason
FROM salary_history h JOIN staff_member s ON s.staff_id = h.staff_id
ORDER BY h.history_id DESC
LIMIT 20""",
    },
]


def find(report_id):
    for r in QUERIES + VIEWS + PROGRAMS:
        if r["id"] == report_id:
            return r
    return None
