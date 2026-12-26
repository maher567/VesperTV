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

## Live reader screen (separate Flutter experiment)

Start the CMS as described above. Keep the account names editor and reader.
Use only disposable local passwords. With Flutter desktop on the same machine,
the experimental target is `flutter run -d linux -t experiments/ramadan_home/reader.dart`
from the repository root. This desktop launch requires Linux build dependencies
and has not been device-tested. No change to the main app or P1.

For the verified path, activate the Django virtual environment so python3 can
import Django, then run from the repository root with Flutter available:

```sh
flutter pub get --offline
flutter test --no-pub -r expanded experiments/ramadan_home/reader_test.dart
```

This test starts a temporary SQLite database and a real Django subprocess on
an ephemeral loopback port. No manual server or saved response file is used.
The test creates fresh random credentials and supplies the reader password
over a pipe. Admin form submissions publish and withdraw the synthetic episode.
The permission change uses the test process ORM. Restart binds the same port.
Set PREVIEW_DIR to an existing private directory for a PNG if the Linux fonts
listed in capture_fonts.dart and FLUTTER_ROOT are available.

Use دخول, then تحديث after each editorial change. The shelf displays the
first available series. Refresh hides the previous result while it requests
manifest, catalog and meta through ArchiveApiService. Denial or redirect ends
the local session. No background polling or live push. Open an episode for a
metadata dialog and use رجوع to return. خروج sends a CSRF-protected POST,
then clears the in-memory session even if the server is unreachable. A failed
logout cannot guarantee server-side deletion. No cookie is persisted, forwarded
to a media player or sent to another origin. Trust only an isolated machine
with the intended local server bound to the port. HTTP loopback is not a
production authentication scheme.

Next step: design authenticated media delivery and expiry at the player
boundary, with explicit renewal and revocation checks. The fixture WAV is
synthetic silence. No video playback, production login or PostgreSQL is tested.

## Opt-in local video boundary

The default WAV fixture remains available. In a private disposable Linux
environment with the same Python setup, install no new Python or Dart packages.
The local test uses the system FFmpeg and ffprobe (tested 7.1.5 with libx264).
No encoder or media bytes are distributed. The renderer uses the existing
media_kit and media_kit_video dependencies. Native Linux rendering needs libmpv
and the Flutter Linux build dependencies.

From experiments/ramadan with the virtual environment active:

```sh
python video_acceptance.py
R27_VIDEO=1 python manage.py check
R27_VIDEO=1 python manage.py serve
```

Use the editor to publish a fictional episode. From the repository root in
another terminal launch the **separate experiment** with
`flutter run -d linux -t experiments/ramadan_home/video_reader.dart`.
Sign in as reader, refresh, select an episode and choose تشغيل داخل التطبيق.
All episodes share one generated 4-second silent pattern. The test uses
a disposable CMS on a separate port and needs no manual server:

```sh
R27_VIDEO=1 flutter test --no-pub -r expanded experiments/ramadan_home/reader_test.dart
```

The reader resolves the stream anew via ArchiveApiService and accepts only the
expected MP4 path on its original loopback port. Both endpoints check the
Django session, reader permission and release on every request. No redirect,
bearer URL, player cookie or persistent download. The entire small response
(up to 1 MiB) is staged in a new temporary directory. The media_kit Media
object carries only the file path. The directory is removed when the player
route returns or opening fails. A crash may leave a temporary file. Revoking
access blocks subsequent requests, not an in-flight response, staged file or
buffered frames. This is unsuitable for protected production content.

The widget test replaces the native open callback, inspects the Media and
checks file cleanup. The Python test checks actual HTTP responses, the silent
track layout and replay after logout and expiry. Neither proves visible
rendering. Next verify the first frame, end and Back with libmpv on a disposable
desktop. Production delivery still needs a separate review of short segment
authorization, expiry and player buffer behavior.
