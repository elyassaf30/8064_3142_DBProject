"""
Student Welfare - the web application of Stage E.

A Flask site that works directly against the integrated PostgreSQL database
(college_db): screens for every table (read, add, update, delete), and a screen
that runs the queries of Stage B and the programs of Stage D.
"""

import os
import re
from datetime import date

import psycopg2
import psycopg2.extras
from flask import (Flask, abort, flash, g, jsonify, redirect, render_template,
                   request, session, url_for)

import i18n
import reports
from schema import REFS, SCREENS, TABLES, screen_of

app = Flask(__name__)
app.secret_key = os.environ.get("APP_SECRET", "student-welfare-stage-e")

PAGE_SIZE = 25


# ===========================================================================
# Database
# ===========================================================================
def get_db():
    if "db" not in g:
        g.db = psycopg2.connect(
            host=os.environ.get("DB_HOST", "localhost"),
            port=os.environ.get("DB_PORT", "5432"),
            dbname=os.environ.get("DB_NAME", "college_db"),
            user=os.environ.get("DB_USER", "postgres"),
            password=os.environ.get("DB_PASSWORD", ""),
        )
    return g.db


@app.teardown_appcontext
def close_db(_exc):
    db = g.pop("db", None)
    if db is not None:
        db.close()


def query(sql, params=None, one=False):
    with get_db().cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
        cur.execute(sql, params)
        rows = cur.fetchall()
    get_db().rollback()          # read only: end the transaction
    return (rows[0] if rows else None) if one else rows


FRIENDLY = {
    "fk_delete":  ("Cannot delete: there are {t} that belong to this record.",
                   "אי אפשר למחוק: יש רשומות בטבלה \"{t}\" שמקושרות לרשומה הזו."),
    "fk_insert":  ("The value you picked does not exist in {t}.",
                   "הערך שבחרתם לא קיים בטבלה \"{t}\"."),
    "unique":     ("This value already exists. It must be unique.",
                   "הערך הזה כבר קיים. הוא חייב להיות ייחודי."),
    "check":      ("A value is not allowed by the rules of the table.",
                   "אחד הערכים לא עומד בכללים של הטבלה."),
    "exclusion":  ("The dates overlap another record of the same student.",
                   "התאריכים חופפים לרשומה אחרת של אותו סטודנט."),
    "not_null":   ("A required field is empty.", "שדה חובה ריק."),
    "format":     ("A value has the wrong format.", "אחד הערכים בפורמט לא נכון."),
}

# Rules of the tables, in words (constraint name -> explanation)
CONSTRAINT_HINTS = {
    "chk_room_number_floor": ("The room number must start with the floor number (room 304 is on floor 3).",
                              "מספר החדר חייב להתחיל במספר הקומה (חדר 304 נמצא בקומה 3)."),
    "chk_gym_plan": ("A gym membership is for 1, 3, 6 or 12 months.",
                     "מנוי לחדר כושר הוא לחודש, 3 חודשים, חצי שנה או שנה."),
    "chk_tutoring_max_4_hours": ("A tutoring session is up to 4 hours.", "שיעור עזר נמשך עד 4 שעות."),
    "chk_tutoring_not_self": ("A student cannot tutor themselves.", "סטודנט לא יכול ללמד את עצמו."),
    "chk_room_capacity": ("A room has 1 to 6 beds.", "בחדר יש בין 1 ל-6 מיטות."),
    "chk_assigned_dates": ("The end date must be after the start date.", "תאריך הסיום חייב להיות אחרי תאריך ההתחלה."),
    "chk_gym_dates": ("The end date must be after the start date.", "תאריך הסיום חייב להיות אחרי תאריך ההתחלה."),
    "chk_staff_salary": ("The base salary is at least 5,000.", "שכר הבסיס הוא לפחות 5,000."),
    "chk_student_birth_date": ("A student must be at least 16 years old.", "סטודנט חייב להיות בן 16 לפחות."),
    "chk_student_phone": ("A phone number starts with 0 and has 9-10 digits.", "מספר טלפון מתחיל ב-0 ויש בו 9-10 ספרות."),
    "chk_staff_phone": ("A phone number starts with 0 and has 9-10 digits.", "מספר טלפון מתחיל ב-0 ויש בו 9-10 ספרות."),
    "chk_menu_item_price": ("The price is more than 0 and up to 500.", "המחיר גדול מ-0 ועד 500."),
    "chk_includes_quantity": ("The quantity is 1 to 20.", "הכמות היא בין 1 ל-20."),
    "chk_purchase_date": ("A purchase date cannot be in the future.", "תאריך רכישה לא יכול להיות בעתיד."),
}


def friendly_message(err):
    """A message for the user (in their language), and the original message of the database."""
    from i18n import table_name, pick
    L = lang()
    tech = db_message(err)
    code = getattr(err, "pgcode", None) or ""
    diag = getattr(err, "diag", None)
    constraint = getattr(diag, "constraint_name", None) if diag else None
    msg = tech
    if code in ("23503", "23001"):          # foreign key (23001 = ON DELETE RESTRICT)
        tables = re.findall(r'table "(\w+)"', tech)
        if tech.startswith("update or delete") and len(tables) >= 2:
            msg = pick(FRIENDLY["fk_delete"], L).format(t=table_name(tables[-1], L))
        else:
            target = re.search(r'not present in table "(\w+)"', tech)
            msg = pick(FRIENDLY["fk_insert"], L).format(t=table_name(target.group(1), L) if target else "")
    elif code == "23505":
        msg = pick(FRIENDLY["unique"], L)
    elif code == "23P01" and constraint:
        msg = pick(FRIENDLY["exclusion"], L)
    elif code == "23514" and constraint:          # a CHECK of the table (not a trigger)
        msg = pick(CONSTRAINT_HINTS[constraint], L) if constraint in CONSTRAINT_HINTS else pick(FRIENDLY["check"], L)
    elif code == "23502":
        msg = pick(FRIENDLY["not_null"], L)
    elif code.startswith("22"):
        msg = pick(FRIENDLY["format"], L)
    # otherwise (a trigger or a procedure raised it) the message is already clear
    return msg, (tech if msg != tech else "")


def flash_error(e):
    if isinstance(e, psycopg2.Error):
        msg, tech = friendly_message(e)
        flash(msg + ("||" + tech if tech else ""), "error")
    else:
        flash(str(e), "error")


def db_message(err):
    """A short, readable message from a database error."""
    diag = getattr(err, "diag", None)
    msg = (diag.message_primary if diag and diag.message_primary else str(err)).strip()
    detail = diag.message_detail if diag and diag.message_detail else ""
    return msg + (f" ({detail})" if detail else "")


# ===========================================================================
# Language
# ===========================================================================
def lang():
    return session.get("lang", "en")


@app.context_processor
def inject_helpers():
    L = lang()
    return {
        "L": L,
        "t": lambda key: i18n.text(key, L),
        "tname": lambda table: i18n.table_name(table, L),
        "pick": lambda pair: i18n.pick(pair, L),
        "rcol": lambda name: i18n.report_column(name, L),
        "SCREENS": SCREENS,
        "TABLES": TABLES,
    }


@app.route("/lang/<code>")
def set_lang(code):
    session["lang"] = "he" if code == "he" else "en"
    return redirect(request.referrer or url_for("home"))


# ===========================================================================
# Building the SQL for a table (with the names behind the foreign keys)
# ===========================================================================
def table_def(table):
    if table not in TABLES:
        abort(404)
    return TABLES[table]


def ref_label_sql(ref_name, alias):
    return REFS[ref_name]["label"].format(a=alias)


def select_sql(table):
    """SELECT with one display column per column. A foreign key shows the name it points to."""
    tdef = TABLES[table]
    fields, joins = [], []
    for i, c in enumerate(tdef["columns"]):
        fields.append(f"t.{c['name']} AS {c['name']}")
        if c["ref"]:
            ref = REFS[c["ref"]]
            a = f"r{i}"
            joins.append(f"LEFT JOIN {ref['table']} {a} ON {a}.{ref['key']} = t.{c['name']}")
            fields.append(f"{ref_label_sql(c['ref'], a)} AS {c['name']}__label")
    return f"SELECT {', '.join(fields)} FROM {table} t {' '.join(joins)}", fields


def search_expr(table):
    tdef = TABLES[table]
    parts = []
    for i, c in enumerate(tdef["columns"]):
        if c["ref"]:
            parts.append(f"COALESCE({ref_label_sql(c['ref'], f'r{i}')}, '')")
        else:
            parts.append(f"COALESCE(t.{c['name']}::text, '')")
    return "concat_ws(' ', " + ", ".join(parts) + ")"


def key_where(table, alias="t"):
    return " AND ".join(f"{alias}.{k} = %({k})s" for k in TABLES[table]["key"])


def column(table, name):
    for c in TABLES[table]["columns"]:
        if c["name"] == name:
            return c
    return None


# ===========================================================================
# Reading form values
# ===========================================================================
REF_VALUE = re.compile(r"\(#(\d+)\)\s*$")


def parse_value(c, raw):
    """Turns the text typed in the form into a value for the database."""
    if c["type"] == "bool":
        return raw in ("on", "true", "1", "yes")
    raw = (raw or "").strip()
    if raw == "":
        return None
    if c["ref"]:
        m = REF_VALUE.search(raw)
        if m:
            return int(m.group(1))
        if raw.isdigit():
            return int(raw)
        raise ValueError(f"{raw}: pick a value from the list")
    if c["type"] == "int":
        return int(raw)
    return raw


def form_values(table, columns):
    values = {}
    for c in columns:
        try:
            values[c["name"]] = parse_value(c, request.form.get(c["name"]))
        except ValueError as e:
            raise ValueError(f"{i18n.column_name(c['name'], lang())}: {e}")
    return values


def key_values(table, source):
    vals = {}
    for k in TABLES[table]["key"]:
        c = column(table, k)
        vals[k] = parse_value(c, source.get(k))
        if vals[k] is None:
            return None
    return vals


def ref_display(ref_name, value):
    """'Name (#id)' for a foreign key value, as shown in the pick-list."""
    if value is None:
        return ""
    ref = REFS[ref_name]
    row = query(f"SELECT {ref_label_sql(ref_name, 'x')} AS label FROM {ref['table']} x "
                f"WHERE x.{ref['key']} = %s", (value,), one=True)
    return f"{row['label']} (#{value})" if row else str(value)


def form_display(table, record):
    """The values to put in the form fields (foreign keys as 'Name (#id)')."""
    shown = {}
    for c in TABLES[table]["columns"]:
        v = record.get(c["name"]) if record else None
        if c["ref"]:
            shown[c["name"]] = ref_display(c["ref"], v) if v is not None else ""
        elif c["type"] == "time" and v is not None:
            shown[c["name"]] = v.strftime("%H:%M")
        else:
            shown[c["name"]] = v
    return shown


def next_id(table):
    """For a new row: suggest the next free number of a simple numeric key."""
    keys = TABLES[table]["key"]
    k = keys[-1]
    c = column(table, k)
    if c["type"] != "int" or c["ref"] or c["auto"]:
        return {}
    row = query(f"SELECT COALESCE(MAX({k}), 0) + 1 AS n FROM {table}", one=True)
    return {k: row["n"]}


# ===========================================================================
# Screens
# ===========================================================================
@app.route("/")
def home():
    try:
        stats = query("""
            SELECT (SELECT COUNT(*) FROM student)       AS students,
                   (SELECT COUNT(*) FROM staff_member)  AS staff,
                   (SELECT COUNT(*) FROM building)      AS buildings,
                   (SELECT COUNT(*) FROM room)          AS rooms,
                   (SELECT COUNT(*) FROM meal_purchase) AS purchases,
                   (SELECT COUNT(*) FROM menu_item)     AS items""", one=True)
        fullest = query("""
            SELECT b.building_name, b.campus, r.beds, COALESCE(o.residents, 0) AS residents,
                   ROUND(100.0 * COALESCE(o.residents, 0) / r.beds) AS pct
            FROM building b
            JOIN (SELECT building_id, SUM(capacity) AS beds FROM room GROUP BY building_id) r
                 ON r.building_id = b.building_id
            LEFT JOIN (SELECT building_id, COUNT(*) AS residents FROM assigned_to
                       WHERE DATE '2025-12-01' >= start_date AND DATE '2025-12-01' < end_date
                       GROUP BY building_id) o ON o.building_id = b.building_id
            ORDER BY pct DESC, b.building_name LIMIT 5""")
        top_items = query("""
            SELECT m.item_name, c.category_name, SUM(i.quantity) AS sold
            FROM includes i JOIN menu_item m ON m.item_id = i.item_id
            JOIN menu_category c ON c.category_id = m.category_id
            GROUP BY m.item_id, m.item_name, c.category_name
            ORDER BY sold DESC LIMIT 5""")
    except psycopg2.Error as e:
        return render_template("error.html", message=db_message(e)), 500
    return render_template("home.html", stats=stats, fullest=fullest, top_items=top_items)


@app.route("/screen/<name>")
def screen(name):
    if name not in SCREENS:
        abort(404)
    counts = {}
    for table in SCREENS[name]["tables"]:
        counts[table] = query(f"SELECT COUNT(*) AS n FROM {table}", one=True)["n"]
    return render_template("screen.html", name=name, counts=counts)


@app.route("/t/<table>")
def table_list(table):
    tdef = table_def(table)
    q = request.args.get("q", "").strip()
    page = max(int(request.args.get("page", 1) or 1), 1)
    base, _ = select_sql(table)
    where, params = "", {}
    if q:
        where = f" WHERE {search_expr(table)} ILIKE %(q)s"
        params["q"] = f"%{q}%"
    order = ", ".join(f"t.{k}" for k in tdef["key"])
    if table == "salary_history":
        order = "t.history_id DESC"
    total = query(f"SELECT COUNT(*) AS n FROM ({base}{where}) x", params, one=True)["n"]
    page = min(page, max((total + PAGE_SIZE - 1) // PAGE_SIZE, 1))     # not past the last page
    params.update(limit=PAGE_SIZE, offset=(page - 1) * PAGE_SIZE)
    rows = query(f"{base}{where} ORDER BY {order} LIMIT %(limit)s OFFSET %(offset)s", params)
    pages = max((total + PAGE_SIZE - 1) // PAGE_SIZE, 1)
    return render_template("table.html", table=table, tdef=tdef, rows=rows, q=q,
                           page=page, pages=pages, total=total, screen=screen_of(table),
                           colname=lambda c: i18n.column_name(c, lang(), c in tdef["key"] and not column(table, c)["ref"]))


@app.route("/t/<table>/new", methods=["GET", "POST"])
def table_new(table):
    tdef = table_def(table)
    if tdef.get("readonly"):
        flash(i18n.text("readonly_note", lang()), "info")
        return redirect(url_for("table_list", table=table))
    columns = [c for c in tdef["columns"] if not c["auto"]]
    if request.method == "POST":
        try:
            values = form_values(table, columns)
            names = list(values)
            sql = (f"INSERT INTO {table} ({', '.join(names)}) "
                   f"VALUES ({', '.join('%(' + n + ')s' for n in names)})")
            db = get_db()
            with db.cursor() as cur:
                cur.execute(sql, values)
            db.commit()
            flash(i18n.text("saved", lang()), "ok")
            return redirect(url_for("table_list", table=table))
        except (ValueError, psycopg2.Error) as e:
            get_db().rollback()
            flash_error(e)
        shown = dict(request.form)
    else:
        shown = next_id(table)
        if any(c["name"] == "purchase_date" for c in columns):
            shown.setdefault("purchase_date", date.today().isoformat())
    return render_template("form.html", table=table, tdef=tdef, columns=columns,
                           shown=shown, mode="new", screen=screen_of(table),
                           colname=lambda c: i18n.column_name(c, lang(), c in tdef["key"] and not column(table, c)["ref"]))


@app.route("/t/<table>/edit", methods=["GET", "POST"])
def table_edit(table):
    """Update: the user types the key, the other fields are loaded, then saved."""
    tdef = table_def(table)
    if tdef.get("readonly"):
        flash(i18n.text("readonly_note", lang()), "info")
        return redirect(url_for("table_list", table=table))
    colname = lambda c: i18n.column_name(c, lang(), c in tdef["key"] and not column(table, c)["ref"])
    key_cols = [column(table, k) for k in tdef["key"]]
    edit_cols = [c for c in tdef["columns"] if c["name"] not in tdef["key"] and not c["auto"]]

    if request.method == "POST":
        try:
            keys = key_values(table, request.form)
            values = form_values(table, edit_cols)
            sets = ", ".join(f"{n} = %(v_{n})s" for n in values)
            params = {**keys, **{f"v_{n}": v for n, v in values.items()}}
            db = get_db()
            with db.cursor() as cur:
                cur.execute(f"UPDATE {table} t SET {sets} WHERE {key_where(table)}", params)
                changed = cur.rowcount
            db.commit()
            flash(i18n.text("updated" if changed else "not_found", lang()), "ok" if changed else "error")
            return redirect(url_for("table_list", table=table))
        except (ValueError, psycopg2.Error) as e:
            get_db().rollback()
            flash_error(e)
            return render_template("form.html", table=table, tdef=tdef, columns=edit_cols,
                                   key_cols=key_cols, shown=dict(request.form), mode="edit",
                                   loaded=True, screen=screen_of(table), colname=colname)

    # GET: with the key -> load the record; without -> ask for the key
    record = None
    try:
        keys = key_values(table, request.args)
    except ValueError as e:
        flash(str(e), "error")
        keys = None
    if keys:
        base, _ = select_sql(table)
        record = query(f"{base} WHERE {key_where(table)}", keys, one=True)
        if record is None:
            flash(i18n.text("not_found", lang()), "error")
    shown = form_display(table, record) if record else {k: request.args.get(k, "") for k in tdef["key"]}
    return render_template("form.html", table=table, tdef=tdef, columns=edit_cols, key_cols=key_cols,
                           shown=shown, mode="edit", loaded=record is not None,
                           screen=screen_of(table), colname=colname)


@app.route("/t/<table>/delete", methods=["POST"])
def table_delete(table):
    table_def(table)
    try:
        keys = key_values(table, request.form)
        if not keys:
            raise ValueError(i18n.text("not_found", lang()))
        db = get_db()
        with db.cursor() as cur:
            cur.execute(f"DELETE FROM {table} t WHERE {key_where(table)}", keys)
            deleted = cur.rowcount
        db.commit()
        flash(i18n.text("deleted" if deleted else "not_found", lang()), "ok" if deleted else "error")
    except (ValueError, psycopg2.Error) as e:
        get_db().rollback()
        flash_error(e)
    # back to the list (from the update screen the record no longer exists)
    back = request.referrer or ""
    if not back or "/edit" in back:
        back = url_for("table_list", table=table)
    return redirect(back)


@app.route("/api/lookup/<ref_name>")
def lookup(ref_name):
    """The pick-list of a foreign key: names that match what the user typed."""
    if ref_name not in REFS:
        abort(404)
    ref = REFS[ref_name]
    label = ref_label_sql(ref_name, "x")
    where = [f"({label} ILIKE %(q)s OR x.{ref['key']}::text = %(exact)s)"]
    if ref.get("filter"):
        where.append(ref["filter"].format(a="x"))
    q = request.args.get("q", "").strip()
    rows = query(f"SELECT x.{ref['key']} AS id, {label} AS label FROM {ref['table']} x "
                 f"WHERE {' AND '.join(where)} ORDER BY label LIMIT 15",
                 {"q": f"%{q}%", "exact": q})
    return jsonify([f"{r['label']} (#{r['id']})" for r in rows])


# ===========================================================================
# Reports and programs
# ===========================================================================
def report_params(rep, source):
    params = {}
    for p in rep["params"]:
        raw = (source.get(p["name"]) or "").strip()
        if raw == "" and p["type"] == "date":
            raw = date.today().isoformat()
        if p["type"] == "ref":
            m = REF_VALUE.search(raw)
            raw = m.group(1) if m else raw
            params[p["name"]] = int(raw)
        elif p["type"] == "int":
            params[p["name"]] = int(raw)
        else:
            params[p["name"]] = raw
    return params


def default_params(rep):
    shown = {}
    for p in rep["params"]:
        v = p["default"]
        if p["type"] == "ref" and v:
            v = ref_display(p["ref"], int(v))
        shown[p["name"]] = v or (date.today().isoformat() if p["type"] == "date" else "")
    return shown


@app.route("/reports")
def reports_home():
    return render_template("reports.html", queries=reports.QUERIES, views=reports.VIEWS,
                           programs=reports.PROGRAMS)


@app.route("/reports/<rid>", methods=["GET", "POST"])
def report_run(rid):
    rep = reports.find(rid)
    if not rep:
        abort(404)
    result = {"rows": None, "columns": [], "notices": [], "value": None, "after": None, "total": None}
    shown = default_params(rep)
    ran = False

    if request.method == "POST":
        shown = dict(request.form)
        db = get_db()
        try:
            params = report_params(rep, request.form)
            del db.notices[:]
            kind = rep.get("kind", "query")
            with db.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
                cur.execute(rep["sql"], params or None)
                if kind == "refcursor":
                    cursor_name = cur.fetchone()
                    cursor_name = list(cursor_name.values())[0]
                    result["value"] = cursor_name
                    cur.execute(f'FETCH ALL FROM "{cursor_name}"')
                    rows = cur.fetchall()
                elif kind == "procedure":
                    rows = None
                else:
                    rows = cur.fetchall()
                if kind == "function" and rows:
                    result["value"] = list(rows[0].values())[0]
                if rep.get("after_sql"):
                    cur.execute(rep["after_sql"], params)
                    result["after"] = cur.fetchall()
            if kind == "procedure":
                db.commit()
            else:
                db.rollback()
            if rows is not None:
                result["total"] = len(rows)
                result["rows"] = rows[:300]
            result["notices"] = [n.strip().replace("NOTICE:  ", "") for n in db.notices]
            ran = True
            flash(i18n.text("ran_ok", lang()), "ok")
        except (ValueError, psycopg2.Error) as e:
            db.rollback()
            result["notices"] = [n.strip().replace("NOTICE:  ", "") for n in db.notices]
            flash_error(e)

    return render_template("report_run.html", rep=rep, result=result, shown=shown, ran=ran)


@app.template_filter("cell")
def cell(v):
    if v is None:
        return "—"
    if isinstance(v, bool):
        return i18n.text("yes" if v else "no", lang())
    if isinstance(v, date):
        return v.strftime("%d/%m/%Y")
    return v


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)
