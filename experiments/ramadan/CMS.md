# Local Ramadan editorial pilot

Django 5.2 LTS provides a maintained admin UI, authentication, permissions,
CSRF protection, migrations and an ORM. SQLite keeps this single-machine pilot
persistent. The old adapter remains a separate contract fixture. Only its
manifest and generated one-second silent WAV are reused. No fixture bearer
tokens are accepted. No real programs or accounts are needed.

Validated on Linux with Python 3.12.14 (PSF), SQLite 3.53.1 (public domain),
Django 5.2.20 and asgiref 3.14.0 (BSD-3-Clause per wheel metadata), sqlparse
0.6.1 (three-clause BSD text in the wheel). Retain notices if redistributing
dependencies. Packages are installed separately. The pins target Linux only.
Windows additionally requires tzdata. Windows, PostgreSQL, containers and
optional password hashers have not been tested.

## Start in experiments/ramadan

Use a private disposable OS account. Never forward this port or expose it
through a proxy. Stop any old fixture on port 8765 first.

```sh
umask 077
python3 -m venv "$HOME/.venvs/r27"
. "$HOME/.venvs/r27/bin/activate"
python -m pip install -r requirements.txt
python -m pip check
python manage.py migrate
python accounts.py
python manage.py serve
```

Run accounts.py once per new DB. Enter two distinct disposable local passwords
at the hidden prompts. The server binds only 127.0.0.1. Restart with just the
last command in the same directory. Each process generates a fresh signing key,
so sign in again after restart. Do not use Django runserver.

1. Sign in as editor at http://127.0.0.1:8765/admin/ and add a fictional series.
   Add an episode with positive season and number. Leave the UTC date and time
   blank for a draft. Save a future date and time to schedule it. Set a past
   date and time to publish immediately. Clear both fields to withdraw it.
   Refresh after the deadline. Publication is a read-time condition, with no
   cron job or separate automatic audit event. The first visible episode makes
   its series visible. Withdrawing the last one hides the series.
2. In a separate browser profile use reader at http://127.0.0.1:8765/login/.
   Read /manifest.json and /catalog/series/ramadan.json. Pass the returned
   series ID to /meta/series/{id}.json and a videos[].id to
   /stream/series/{episodeId}.json. The WAV requires the same reader session
   and a still-visible episode. The editor has no viewing rights. No search,
   entitlement service, DRM, production media or Flutter login integration.
3. Inspect editorial changes and denied API reads with
   `python manage.py shell -c 'from cms.models import Audit; print(list(Audit.objects.order_by("id").values()))'`.
   Records contain timestamp, actor ID, action and optional object ID. Admin
   redirects are not API denials. This local log is not tamper-resistant.

## Snapshot and restore

Stop the server. Keep all snapshots outside the repository in private storage.
They include password hashes and sessions. Use a new destination on each run.

```sh
umask 077
python - <<'PY'
from pathlib import Path
import sqlite3
snapshot = Path.home() / "r27-snapshot.sqlite3"
for source, dest in [(Path("local.sqlite3"), snapshot),
                     (snapshot, Path("restored.sqlite3"))]:
    if not source.is_file() or dest.exists():
        raise SystemExit("Missing source or occupied destination")
    src, dst = sqlite3.connect(source), sqlite3.connect(dest)
    src.backup(dst)
    assert dst.execute("pragma integrity_check").fetchone() == ("ok",)
    src.close()
    dst.close()
PY
R27_DB=restored.sqlite3 python manage.py serve
```

## Acceptance

```sh
python manage.py check
python manage.py makemigrations --check --dry-run
export R27_SAMPLE=$(mktemp)
python acceptance.py
cd ../..
flutter pub get --offline
flutter test --no-pub -r expanded experiments/ramadan/cms_client_test.dart
```

The Python test posts real admin forms and reads JSON via localhost HTTP in
temporary databases. A Django test client checks the exact UTC boundary with
an injected clock. It also verifies restart, restore, role separation, audit
redaction and revocation. R27_SAMPLE holds only synthetic API bodies. The
Flutter parser test replays those bodies with MockClient. It does not log the
app in, refresh its cache or play audio. Before production, plan managed keys,
TLS, isolated sessions, permissions per library, durable audit export,
migration and backup drills, dependencies review and load tests.
