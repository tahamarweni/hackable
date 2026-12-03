# "Leaked" archive that a dev left in the public bucket. It is realistic loot:
# it exposes config + source snippets that HINT at the real weaknesses
# (search query, the staff console's ping tool, the username format) WITHOUT
# narrating the attack. No mention of IAM/metadata -- that is the attacker's job.
data "archive_file" "backup" {
  type        = "zip"
  output_path = "${path.module}/.build/cascade-mirror-1.8.2-src.zip"

  source {
    filename = "config.py"
    content  = <<-EOF
      # Cascade Mirror -- app config (do not commit)
      SECRET_KEY = "cascade-dev-secret-2023"
      DB_PATH    = "/opt/cascade/cascade.db"
      DEBUG      = False
      # staff accounts are provisioned as first.last (see notes.md)
    EOF
  }

  source {
    filename = ".env"
    content  = <<-EOF
      DB_USER=cascade_app
      DB_PASS=Sp1n_Up_Th3_M1rr0r
      ASSETS_BASE=${local.assets_base}
    EOF
  }

  source {
    filename = "routes_excerpt.py"
    content  = <<-EOF
      # --- excerpt from views.py (search + ops console) -------------------
      # package search
      q = request.args.get("q", "")
      sql = "SELECT name,version,author FROM packages WHERE name LIKE '%" + q + "%'"
      rows = db.execute(sql).fetchall()

      # ops console: upstream reachability check
      host = request.form.get("host", "")
      if HOST_RE.search(host):                 # validate before use
          out = subprocess.check_output("ping -c 1 " + host, shell=True)
    EOF
  }

  source {
    filename = "notes.md"
    content  = <<-EOF
      # Internal notes

      - Staff sign in at /login. Accounts follow `first.last` (e.g. the maintainers
        listed on the repo). Admins can reach the ops console at /admin.
      - The upstream health-check tool is handy for debugging mirror nodes.
      - TODO: lock down the assets bucket listing before the public launch.
      - TODO: move search off string-built SQL (keeps biting us).
    EOF
  }
}
