"""
Description of the database for the screens.

Every table lists its columns. A column that points to another table (a
foreign key) has a "ref": the screens show the NAME it points to, never the id,
and the forms let the user pick it by name.
"""

# ---------------------------------------------------------------------------
# Things a foreign key can point to, and how to show them by name.
# {a} is replaced by the alias of the joined table.
# ---------------------------------------------------------------------------
REFS = {
    "student": {
        "table": "student", "key": "student_id",
        "label": "{a}.first_name || ' ' || {a}.last_name",
    },
    "staff": {
        "table": "staff_member", "key": "staff_id",
        "label": "{a}.first_name || ' ' || {a}.last_name",
    },
    "dorm_manager": {
        "table": "staff_member", "key": "staff_id",
        "label": "{a}.first_name || ' ' || {a}.last_name",
        "filter": "EXISTS (SELECT 1 FROM dorm_manager x WHERE x.staff_id = {a}.staff_id)",
    },
    "cashier": {
        "table": "staff_member", "key": "staff_id",
        "label": "{a}.first_name || ' ' || {a}.last_name",
        "filter": "EXISTS (SELECT 1 FROM cashier x WHERE x.staff_id = {a}.staff_id)",
    },
    "department": {
        "table": "department", "key": "department_id",
        "label": "{a}.department_name",
    },
    "building": {
        "table": "building", "key": "building_id",
        "label": "{a}.building_name || ' (' || {a}.campus || ')'",
    },
    "course": {
        "table": "training_course", "key": "course_id",
        "label": "{a}.course_name",
    },
    "category": {
        "table": "menu_category", "key": "category_id",
        "label": "{a}.category_name",
    },
    "item": {
        "table": "menu_item", "key": "item_id",
        "label": "{a}.item_name",
    },
    "purchase": {
        "table": "meal_purchase", "key": "purchase_id",
        "label": "'Purchase ' || to_char({a}.purchase_date, 'DD/MM/YYYY') || ' - ' || "
                 "(SELECT s.first_name || ' ' || s.last_name FROM student s WHERE s.student_id = {a}.student_id)",
    },
}


def col(name, type_="text", ref=None, choices=None, required=True, auto=False):
    return {"name": name, "type": type_, "ref": ref, "choices": choices,
            "required": required, "auto": auto}


# ---------------------------------------------------------------------------
# The tables. "key" = the primary key columns (what the user types to update).
# ---------------------------------------------------------------------------
TABLES = {
    # ----- Dormitories -----
    "building": {
        "key": ["building_id"],
        "columns": [
            col("building_id", "int"),
            col("building_name"),
            col("campus"),
            col("num_floors", "int"),
            col("manager_id", "int", ref="dorm_manager"),
        ],
    },
    "room": {
        "key": ["building_id", "room_number"],
        "columns": [
            col("building_id", "int", ref="building"),
            col("room_number", "int"),
            col("floor", "int"),
            col("capacity", "int"),
        ],
    },
    "assigned_to": {
        "key": ["student_id", "building_id", "room_number", "start_date"],
        "columns": [
            col("student_id", "int", ref="student"),
            col("building_id", "int", ref="building"),
            col("room_number", "int"),
            col("start_date", "date"),
            col("end_date", "date"),
            col("monthly_rent", "numeric"),
        ],
    },

    # ----- Dining hall -----
    "menu_category": {
        "key": ["category_id"],
        "columns": [
            col("category_id", "int"),
            col("category_name"),
        ],
    },
    "menu_item": {
        "key": ["item_id"],
        "columns": [
            col("item_id", "int"),
            col("item_name"),
            col("price", "numeric"),
            col("is_vegetarian", "bool", required=False),
            col("category_id", "int", ref="category"),
        ],
    },
    "meal_purchase": {
        "key": ["purchase_id"],
        "columns": [
            col("purchase_id", "int"),
            col("purchase_date", "date"),
            col("payment_method", choices=["cash", "credit_card", "student_card", "mobile"]),
            col("student_id", "int", ref="student"),
            col("cashier_id", "int", ref="cashier"),
        ],
    },
    "includes": {
        "key": ["purchase_id", "item_id"],
        "columns": [
            col("purchase_id", "int", ref="purchase"),
            col("item_id", "int", ref="item"),
            col("quantity", "int"),
        ],
    },

    # ----- Students -----
    "student": {
        "key": ["student_id"],
        "columns": [
            col("student_id", "int"),
            col("first_name"),
            col("last_name"),
            col("phone"),
            col("email"),
            col("birth_date", "date"),
        ],
    },
    "gym_membership": {
        "key": ["membership_id"],
        "columns": [
            col("membership_id", "int"),
            col("student_id", "int", ref="student"),
            col("start_date", "date"),
            col("end_date", "date"),
        ],
    },
    "tutoring_session": {
        "key": ["session_id"],
        "columns": [
            col("session_id", "int"),
            col("course_name"),
            col("session_date", "date"),
            col("hours", "numeric"),
            col("tutor_id", "int", ref="student"),
            col("tutee_id", "int", ref="student"),
        ],
    },

    # ----- Staff & HR -----
    "staff_member": {
        "key": ["staff_id"],
        "columns": [
            col("staff_id", "int"),
            col("first_name"),
            col("last_name"),
            col("phone", required=False),
            col("id_number", required=False),
            col("hire_date", "date"),
            col("base_salary", "numeric"),
            col("department_id", "int", ref="department"),
            col("last_raise_date", "date", required=False, auto=True),
        ],
    },
    "dorm_manager": {
        "key": ["staff_id"],
        "columns": [
            col("staff_id", "int", ref="staff"),
            col("emergency_phone"),
        ],
    },
    "cashier": {
        "key": ["staff_id"],
        "columns": [
            col("staff_id", "int", ref="staff"),
            col("register_number", "int"),
            col("shift", choices=["morning", "evening", "night"]),
        ],
    },
    "administrative_staff": {
        "key": ["staff_id"],
        "columns": [
            col("staff_id", "int", ref="staff"),
            col("office_number"),
            col("management_level", choices=["Entry", "Junior", "Mid", "Senior", "Director",
                                              "Head of Administration"]),
        ],
    },
    "academic_staff": {
        "key": ["staff_id"],
        "columns": [
            col("staff_id", "int", ref="staff"),
            col("research_field"),
            col("tenure_status", choices=["Tenured", "Tenure-Track", "Adjunct",
                                           "Visiting Professor", "Emeritus"]),
        ],
    },
    "department": {
        "key": ["department_id"],
        "columns": [
            col("department_id", "int"),
            col("department_name"),
            col("budget", "numeric"),
        ],
    },
    "training_course": {
        "key": ["course_id"],
        "columns": [
            col("course_id", "int"),
            col("course_name"),
            col("provider_name"),
        ],
    },
    "employee_training": {
        "key": ["staff_id", "course_id", "completion_date"],
        "columns": [
            col("staff_id", "int", ref="staff"),
            col("course_id", "int", ref="course"),
            col("completion_date", "date"),
        ],
    },
    "attendance_record": {
        "key": ["staff_id", "record_id"],
        "columns": [
            col("staff_id", "int", ref="staff"),
            col("record_id", "int"),
            col("work_date", "date"),
            col("clock_in_time", "time"),
            col("clock_out_time", "time", required=False),
        ],
    },
    "salary_history": {
        "key": ["history_id"],
        "readonly": True,     # written only by the trigger trg_salary_change
        "columns": [
            col("history_id", "int", auto=True),
            col("staff_id", "int", ref="staff"),
            col("change_date", "date"),
            col("old_salary", "numeric"),
            col("new_salary", "numeric"),
            col("reason"),
        ],
    },
}

# ---------------------------------------------------------------------------
# The screens (as in the Stage A design) and the tables in each one.
# ---------------------------------------------------------------------------
SCREENS = {
    "dorms":    {"icon": "🏢", "tables": ["building", "room", "assigned_to"]},
    "dining":   {"icon": "🍽️", "tables": ["menu_category", "menu_item", "meal_purchase", "includes"]},
    "students": {"icon": "🎓", "tables": ["student", "gym_membership", "tutoring_session"]},
    "staff":    {"icon": "👥", "tables": ["staff_member", "dorm_manager", "cashier",
                                         "administrative_staff", "academic_staff", "department",
                                         "training_course", "employee_training",
                                         "attendance_record", "salary_history"]},
}


def screen_of(table):
    for name, s in SCREENS.items():
        if table in s["tables"]:
            return name
    return None
