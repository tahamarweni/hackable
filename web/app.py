#!/usr/bin/env python3
"""
Cascade Mirror -- community CDN & package mirror (lab target).
FOR AUTHORIZED CLASSROOM / CTF USE ONLY.

Design goal: look like a real product. Weaknesses exist but are not advertised;
each one takes some work to find and exploit.
  - /search          -> blind-ish UNION SQL injection (raw query)
  - /report          -> stored XSS, surfaced in the staff moderation queue
  - /login           -> no rate limiting (user must be enumerated first)
  - /admin/upstream  -> OS command injection behind weak (partial) validation
  - public S3 bucket -> referenced in page source; sensitive archive if listed
"""
import os
import re
import sqlite3
import subprocess
import hashlib
import time
from flask import (
    Flask, request, render_template, redirect, url_for,
    session, g, Response, abort, jsonify
)

APP_VERSION = "1.8.2"
START_TS = time.time()
DB_PATH = os.environ.get("DB_PATH", os.path.join(os.path.dirname(__file__), "cascade.db"))
ASSETS_BASE = os.environ.get("ASSETS_BASE", "/static")

app = Flask(__name__)
app.secret_key = os.environ.get("FLASK_SECRET", "cascade-dev-secret-2023")


# ------------------------------------------------------------------ db helpers
def get_db():
    if "db" not in g:
        g.db = sqlite3.connect(DB_PATH)
        g.db.row_factory = sqlite3.Row
    return g.db


@app.teardown_appcontext
def close_db(exc):
    db = g.pop("db", None)
    if db is not None:
        db.close()


def init_db():
    db = sqlite3.connect(DB_PATH)
    db.executescript(
        """
        CREATE TABLE IF NOT EXISTS staff (
            id INTEGER PRIMARY KEY, username TEXT, password_hash TEXT,
            role TEXT, email TEXT
        );
        CREATE TABLE IF NOT EXISTS packages (
            id INTEGER PRIMARY KEY, name TEXT, version TEXT, author TEXT,
            downloads INTEGER, size_kb INTEGER, license TEXT,
            last_sync TEXT, description TEXT
        );
        CREATE TABLE IF NOT EXISTS reports (
            id INTEGER PRIMARY KEY, package TEXT, message TEXT,
            reporter TEXT, created TEXT, status TEXT
        );
        """
    )
    if db.execute("SELECT COUNT(*) FROM staff").fetchone()[0] == 0:
        md5 = lambda s: hashlib.md5(s.encode()).hexdigest()
        db.executemany(
            "INSERT INTO staff (username,password_hash,role,email) VALUES (?,?,?,?)",
            [
                ("j.okafor", md5("letmein123"), "admin", "jade.okafor@cascade-mirror.net"),
                ("s.reyes", md5("Spring2023!"), "editor", "sam.reyes@cascade-mirror.net"),
                ("svc-sync", md5("b0t_sync_9921"), "service", "noreply@cascade-mirror.net"),
            ],
        )
    if db.execute("SELECT COUNT(*) FROM packages").fetchone()[0] == 0:
        pkgs = [
            ("left-pad-mirror","1.3.0","@stringworks",184223,12,"MIT","2024-05-11 03:12 UTC","String padding, mirrored."),
            ("jquery-legacy","1.12.4","jquery-foundation",991020,274,"MIT","2024-05-11 02:58 UTC","Legacy jQuery builds."),
            ("color-utils","4.1.2","h.nakamura",20338,41,"Apache-2.0","2024-05-10 23:41 UTC","Color conversion helpers."),
            ("fast-xml-lite","0.9.7","lite-labs",55129,88,"MIT","2024-05-11 01:03 UTC","Tiny XML parser."),
            ("ascii-progress","2.0.1","d.moreau",8812,19,"ISC","2024-05-10 19:22 UTC","Terminal progress bars."),
            ("crypto-shim","3.3.0","secmirror",412881,133,"BSD-3","2024-05-11 03:40 UTC","Legacy crypto shims."),
            ("date-fmt","5.2.0","timeworks",77210,52,"MIT","2024-05-11 00:11 UTC","Date formatting."),
            ("http-tiny","1.1.4","netlite",133904,30,"MIT","2024-05-10 21:05 UTC","Minimal HTTP client."),
        ]
        db.executemany(
            "INSERT INTO packages (name,version,author,downloads,size_kb,license,last_sync,description) VALUES (?,?,?,?,?,?,?,?)",
            pkgs,
        )
    db.commit()
    db.close()


@app.context_processor
def inject_globals():
    return {"assets_base": ASSETS_BASE, "app_version": APP_VERSION}


@app.after_request
def headers(resp):
    resp.headers["X-Cascade-Edge"] = "cdn-fra-3"
    resp.headers.pop("X-Powered-By", None)
    return resp


# ------------------------------------------------------------------ public site
@app.route("/")
def index():
    db = get_db()
    packages = db.execute(
        "SELECT name,version,author,downloads,last_sync FROM packages ORDER BY downloads DESC LIMIT 6"
    ).fetchall()
    total = db.execute("SELECT COUNT(*) FROM packages").fetchone()[0]
    return render_template("index.html", packages=packages, total=total)


@app.route("/packages")
@app.route("/search")
def search():
    # UNION-based SQL injection. Raw interpolation -- the weakness.
    q = request.args.get("q", "")
    results, error = [], None
    if q:
        sql = ("SELECT name, version, author, downloads, license FROM packages "
               f"WHERE name LIKE '%{q}%' OR description LIKE '%{q}%'")
        try:
            results = get_db().execute(sql).fetchall()
        except Exception:
            error = "Search is temporarily unavailable. Please try again."
    popular = get_db().execute(
        "SELECT name FROM packages ORDER BY downloads DESC LIMIT 6"
    ).fetchall()
    return render_template("search.html", q=q, results=results, error=error, popular=popular)


@app.route("/package/<name>")
def package(name):
    row = get_db().execute(
        "SELECT * FROM packages WHERE name = ?", (name,)
    ).fetchone()
    if not row:
        abort(404)
    return render_template("package.html", p=row)


@app.route("/docs")
def docs():
    return render_template("docs.html")


@app.route("/status")
def status():
    # Public status PAGE -- flavour only, no stack/infra disclosure.
    uptime_days = round((time.time() - START_TS) / 86400 + 71.4, 1)
    components = [
        ("Mirror CDN (edge)", "Operational"),
        ("Package sync pipeline", "Operational"),
        ("Search API", "Operational"),
        ("Dashboard", "Operational"),
        ("Status &amp; webhooks", "Operational"),
    ]
    return render_template("status.html", components=components, uptime=uptime_days)


@app.route("/healthz")
def healthz():
    return jsonify(status="ok")


@app.route("/report", methods=["GET", "POST"])
def report():
    saved = False
    if request.method == "POST":
        db = get_db()
        db.execute(
            "INSERT INTO reports (package,message,reporter,created,status) VALUES (?,?,?,?, 'open')",
            (request.form.get("package", ""), request.form.get("message", ""),
             request.form.get("reporter", "anonymous"),
             time.strftime("%Y-%m-%d %H:%M")),
        )
        db.commit()
        saved = True
    return render_template("report.html", saved=saved)


@app.route("/robots.txt")
def robots():
    return Response("User-agent: *\nDisallow: /admin\nDisallow: /internal\n",
                    mimetype="text/plain")


# ------------------------------------------------------------------ staff area
@app.route("/login", methods=["GET", "POST"])
def login():
    # No rate limiting / lockout -- but the username must be known first.
    error = None
    if request.method == "POST":
        u = request.form.get("username", "")
        p = request.form.get("password", "")
        row = get_db().execute(
            "SELECT username, role FROM staff WHERE username=? AND password_hash=?",
            (u, hashlib.md5(p.encode()).hexdigest()),
        ).fetchone()
        if row:
            session["user"] = row["username"]
            session["role"] = row["role"]
            return redirect(url_for("admin"))
        error = "Invalid username or password."
    return render_template("login.html", error=error)


@app.route("/logout")
def logout():
    session.clear()
    return redirect(url_for("index"))


def require_staff():
    if not session.get("user"):
        abort(403)


@app.route("/admin")
def admin():
    require_staff()
    db = get_db()
    stats = {
        "packages": db.execute("SELECT COUNT(*) FROM packages").fetchone()[0],
        "open_reports": db.execute("SELECT COUNT(*) FROM reports WHERE status='open'").fetchone()[0],
        "staff": db.execute("SELECT COUNT(*) FROM staff").fetchone()[0],
    }
    return render_template("admin.html", stats=stats, result=None, host=None)


@app.route("/admin/reports")
def admin_reports():
    require_staff()
    reports = get_db().execute(
        "SELECT package, message, reporter, created FROM reports ORDER BY id DESC"
    ).fetchall()
    # Moderation queue renders submitted text unescaped -> stored XSS.
    return render_template("admin_reports.html", reports=reports)


# weak, bypassable validation -- re.search (partial) instead of fullmatch
_HOST_RE = re.compile(r"^[A-Za-z0-9._\-]{1,60}")


@app.route("/admin/upstream", methods=["POST"])
def upstream_check():
    require_staff()
    host = request.form.get("host", "").strip()
    db = get_db()
    stats = {
        "packages": db.execute("SELECT COUNT(*) FROM packages").fetchone()[0],
        "open_reports": db.execute("SELECT COUNT(*) FROM reports WHERE status='open'").fetchone()[0],
        "staff": db.execute("SELECT COUNT(*) FROM staff").fetchone()[0],
    }
    if not _HOST_RE.search(host):
        return render_template("admin.html", stats=stats,
                               result="✗ Invalid upstream host.", host=host)
    try:
        out = subprocess.check_output(
            f"ping -c 1 -W 2 {host}", shell=True, stderr=subprocess.STDOUT, timeout=10
        ).decode(errors="replace")
    except subprocess.CalledProcessError as e:
        out = e.output.decode(errors="replace")
    except Exception as e:
        out = str(e)
    return render_template("admin.html", stats=stats, result=out, host=host)


@app.errorhandler(403)
def e403(e):
    return render_template("404.html", code=403,
                           msg="You don't have access to this area."), 403


@app.errorhandler(404)
def e404(e):
    return render_template("404.html", code=404,
                           msg="We couldn't find that page."), 404


if __name__ == "__main__":
    init_db()
    app.run(host="0.0.0.0", port=8000, debug=False)
