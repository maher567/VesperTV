# Local Ramadan reader in the Android preview

Both startup and the Home preview row call `previewRoute()`. Only an Android
debug build with `VESPER_ALPHA=true` exposes P1. Generate its required offline
asset with `bash tool/preview_clip.sh` at the repo root. The offline button
does not use Django. The separate فهرس المطوّر المحلي button additionally
requires `--dart-define=VESPER_LOCAL_CMS=true`. Keep the Android Gradle
`vesperAlpha=true` flag paired with the Dart alpha flag for any device build.
No network login starts on boot. Only tap دخول after starting your own server.

## Focused test on Linux

Use Python 3.12 in a private virtual environment with the packages pinned in
requirements.txt, FFmpeg with libx264, and the project's Flutter dependencies.
Run from the repo root with that Python first on PATH.

```sh
bash tool/preview_clip.sh
flutter test --no-pub test/internal_preview_test.dart --name 'ordinary builds|preview isolates'
flutter test --no-pub --dart-define=VESPER_ALPHA=true --dart-define=VESPER_LOCAL_CMS=true experiments/ramadan/app_route_test.dart
```

The widget harness uses the app route in a minimal MaterialApp, a random
loopback port, an ephemeral SQLite database and random credentials via stdin.
It exercises Django admin publishing and withdrawal, permission loss, CSRF,
the ArchiveApiService catalog and a generated silent eight-second MP4 over 1 MiB.
It substitutes a controller at the Android decoder boundary. It does not
boot the full application or establish device playback.

## Optional manual server

On a private disposable system in the same loopback namespace as the client,
run from experiments/ramadan with a fresh disposable database.

```sh
umask 077
python3 manage.py migrate
python3 accounts.py
R27_VIDEO=1 python3 manage.py serve
```

Enter distinct throwaway passwords at the prompts. Django stores salted hashes.
Use editor at http://127.0.0.1:8765/admin/ to add one fictional series and an
episode with a past UTC release, project provenance and active UTC window (see below). In the preview, select فهرس المطوّر المحلي
and enter the reader password. Use تحديث after changing release or clearing
it. Use خروج to invalidate the server session. Back discards local cookies.
The host's loopback is **not** Android's loopback. No bridge, LAN fallback,
proxy, port forwarding or Android security exception is configured here.
The endpoint is HTTP on 127.0.0.1 only. Trust the local process and use no
real credentials. Restart invalidates signed sessions.

The app keeps session cookies in memory and passes only a local file to
the isolated P1 player. The preview requests sequential HTTP ranges up
to 64 KiB, requiring a matching 206, byte positions, stable total, MP4 type,
ftyp signature and exact lengths. Each stream chunk is written to disk
before consuming the next. This removes the full-file Dart buffer, without
bounding OS, decoder or networking memory. The disk cap is 25 windows
(1,638,400 bytes), the smallest whole number covering the measured
1,600,028-byte synthetic fixture. An encoder producing more fails closed.
Playback waits for the complete file. No relay, credentials or network URL
are passed to the player. This assumes the immutable synthetic clip only.
Each new range rechecks access. Withdrawal blocks new requests, cannot recall bytes
already delivered, and is reflected on refresh. Normal exit removes temporary
files, process termination may leave cache files. Production requires a
separate transport, identity, revocation and streaming design.

Adapted from VesperTV 19f133b31eafbb95876981c0fb91c6a993b4ae19 under
GPL-3.0-only. Django, asgiref and sqlparse are separately installed BSD
dependencies. No wheels, FFmpeg, media or database are distributed here.

For an optional local widget capture set PREVIEW_DIR to an existing private
directory outside Git before the app_route_test command. The test uses
installed Noto Sans Arabic, DejaVu Sans and Flutter Material Icons and saves
ramadan-catalog-wide.png and ramadan-catalog-phone.png after publishing. The harness applies a dark theme and local fonts.
Do not include this file in a commit.

The connected shelf requests 50 series at a time. عرض المزيد requests the
next offset and focuses the first new title. Refresh discards extra pages
and ignores delayed page responses. IDs are deduplicated in server order.
Offset pagination is not a snapshot. After edits, refresh from the first
page to pick up rows that moved across a boundary. An exact multiple of
50 can require one empty request to discover the end.
Select a title with touch or remote OK to fetch only that series. Refresh
removes stale content and keeps the selection by series ID when still visible.
The video scenario creates three series and five episodes through Django
admin. It checks selection, return focus, withdrawal and permission loss.
For the separate fast-failure and retry check run
`flutter test --no-pub test/ramadan_shelf_test.dart`.

For the 52-title synthetic scenario, use the app_route_test command above
with --plain-name 'CMS second page'. It seeds bulk fixture rows directly in
the disposable test database and exercises reader requests through Django.
The shelf widget test also simulates a 503, overlap and a late response.

## Optional local PostgreSQL acceptance run

SQLite remains the default. Run from experiments/ramadan in a disposable
unprivileged Linux environment with Python 3.12 and PostgreSQL 17 server
and matching client tools (initdb, pg_ctl, pg_dump, pg_restore) on PATH.
Use a clean virtual environment. Install libpq separately.

```sh
python -m pip install -r requirements-postgres.txt
python -m pip check
python -B postgres_acceptance.py -v
python -B acceptance.py -v
```

The PostgreSQL runner creates a fresh 0700 directory under /tmp, removes
ambient PG*, R27_* and DJANGO_* configuration in its own process and
starts a socket-only cluster with peer authentication and TCP disabled.
Only the test owner can connect as the limited r27_app database owner.
The runner sets R27_PG_SOCKET and R27_DB (r27_test or r27_restore)
for Django and its children. Do not point these at an existing database.
The editor and reader are separate Django accounts. They do not receive
database credentials. The HTTP endpoint binds only to 127.0.0.1.

The exercise migrates a fresh database, uses Django admin and HTTP to
check publishing and permissions, and injects just the clock into the
Django test client at the schedule boundary. Two independent transactions
race to insert the same draft. After a real cluster restart, pg_dump -Fc
and pg_restore --single-transaction restore a separate empty database.
The reader checks both copies after withdrawal in the restored one.
The cluster, private log and dump are temporary. An interrupted run may
require cleaning up the isolated test environment. This is not a production
backup, load benchmark, or general database connection facility.

Verified locally with PostgreSQL/libpq 17.12 (PostgreSQL License),
Django 5.2.20 (BSD-3-Clause), Psycopg 3.3.11 (LGPL-3.0-only, pure Python
with system libpq) and typing_extensions 4.16.0 (PSF-2.0).
Packages are installed separately. No third-party binaries are bundled.

## Flutter route with the disposable PostgreSQL backend

Use the PostgreSQL prerequisites above plus FFmpeg/libx264 and the existing
Flutter setup. From the project root with the virtual environment first on
PATH, run the same Android preview route in the widget harness.

```sh
R27_TEST_POSTGRES=1 flutter test --no-pub -j 1 -r expanded \
  --dart-define=VESPER_ALPHA=true --dart-define=VESPER_LOCAL_CMS=true \
  experiments/ramadan/app_route_test.dart --name 'CMS second page|CSRF enforced'
```

Omit R27_TEST_POSTGRES to keep the default SQLite fixture. This switch
belongs only to the test runner. It never supplies a database URL to Flutter.
Each test creates its own private cluster and migrates r27_test. Before
announcing its loopback port, the Django process checks the connected
database, limited role, PostgreSQL 17 version and Unix socket via SQL.
The diagnostic prints only the numeric version and fixed status labels.

The page scenario seeds the bulk rows locally. The reader selects title 52
and requests its synthetic clip. The editor withdraws that episode through
Django admin. The scenario checks the audit action and HTTP 404 for both
the stream descriptor and MP4 through an authenticated reader, then checks
the stale card, refresh and reader permission loss in Flutter. The player
uses a fake controller with real temporary bytes. No device rendering,
production database or revocation of already buffered media is exercised.

### Local MP4 byte ranges

Run `python3 -B range_acceptance.py -v` here in the Django environment
with FFmpeg and libx264 installed. The test uses a disposable SQLite database,
loopback HTTP and generated credentials. It sets `R27_LARGE_CLIP=1` alongside
`R27_VIDEO=1` for the >1 MiB case, then checks the default small
MP4 on a fresh server. The route harness enables the same large fixture.
For focused client validation run from the project root:
`flutter test --no-pub experiments/ramadan/clip_range_test.dart`.

The local WSGI server generates one silent fragmented MP4 into a private
temporary file at startup. It keeps the file until process exit and reads
at independent offsets in blocks up to 64 KiB (Unix os.pread). This bounds
application reads, not total process memory or file size. Each request to
the stream's media URL checks reader permission and publication before
revealing size. HEAD returns 200 and the full length without a body. GET
returns 200, or 206 for a single inclusive bytes range (including open end
or suffix). Malformed, multipart or unsatisfiable bytes ranges return 416
with bytes */size. Unknown units and If-Range fall back to full GET because
there is no validator. No in-flight cancellation or recovery of delivered
bytes is provided. This does not implement live encoding or client seeking.

### Reader schedule in the connected developer preview

Migrate through 0006. Existing release and announcement settings survive,
but no legacy episode receives a provenance or window automatically. Review
both settings before re-enabling any synthetic fixture. In the episode
editor select منشأ المادة only for the project's generated silent fixtures,
then set UTC start, exclusive end and release. The later of start and release
is the first playable instant. Both must precede end. This local attestation
does not establish legal rights or implement DRM or territorial controls.

Explicit announcement is off by default. Clearing release withdraws the row
and resets consent. A future eligible announcement shows عرض قادم, season,
episode number and effective time only. The series name appears in the slot
when due. Expired slots disappear. Catalog, metadata and both images require
at least one available episode. Each new stream or media request must qualify
individually. Received bytes cannot be recalled. Publication counts on the
editor desk refer to release dates, while availability also checks rights.

Run `python3 -B episode_window_acceptance.py -v` for SQLite loopback HTTP
checks with a controlled UTC clock. `art_upgrade.py` also checks populated
PostgreSQL 0005 to 0006, explicit re-attestation and restore.

Open جدول العرض after signing in. The reader-only GET /schedule.json
returns up to ten upcoming and ten most recent announced slots. The server
checks effective time <= UTC now < end. Flutter converts the timestamp
to device-local time. Opening or refreshing with تحديث المواعيد replaces
the list and its inline badges. No persistent reminders, polling, push or
OS permissions. Changes require a refresh while the screen stays open.
Returning to the catalog fetches it again using the same reader session.

Focused test from the repo root with the environment described above:

```sh
TZ=Asia/Riyadh R27_TEST_SCHEDULE=1 flutter test --no-pub -j 1 -r expanded \
  --dart-define=VESPER_ALPHA=true --dart-define=VESPER_LOCAL_CMS=true \
  experiments/ramadan/app_route_test.dart --name 'CMS schedule'
```

The SQLite harness controls the publication clock only inside the test
process. It crosses 2027-02-09 22:30 UTC at microsecond precision with
real admin and reader HTTP requests. There is no HTTP clock override.

### PostgreSQL schedule upgrade rehearsal

Use the PostgreSQL 17 prerequisites above. From the repo root run:

```sh
TZ=Asia/Riyadh R27_TEST_POSTGRES=1 R27_TEST_SCHEDULE=1 \
  flutter test --no-pub -j 1 -r expanded --dart-define=VESPER_ALPHA=true \
  --dart-define=VESPER_LOCAL_CMS=true experiments/ramadan/app_route_test.dart \
  --name 'CMS schedule'
```

Both switches are required. The disposable fixture checks PostgreSQL and
the limited socket role, migrates CMS to 0001 and uses Django historical
models to persist a draft, a future episode and an audit entry alongside
the editor and reader accounts. It applies 0002, reconnects and compares
the rows and effective permissions, checking that neither episode was
announced. The local WSGI server then uses this same database for the
reader edit denial, editor announcement, time boundary and Flutter journey.
This is a forward migration test, not a production migration or rollback.

### Local synthetic channels (0003)

Use the private demo database and editor/reader accounts above. Run
`python3 manage.py migrate`, then explicitly opt in with
`python3 accounts.py --channels`. Migration alone grants no channel access.
Start `R27_VIDEO=1 python3 manage.py serve` on loopback. In Django admin,
open قنوات تجريبية, enter a name, group and positive position, and save.
For this project's local silent test patterns only, select منشأ المادة
and supply both UTC bounds. Check منشورة to publish or clear it to withdraw.
Migration 0005 keeps old publication flags but assigns no provenance or
dates. Recheck each old row before explicitly attesting it. There is no URL
field. This editorial record does not establish legal rights.

The reader index, source, MP4, static and rolling HLS playlists and segments
require a published channel and a recognized origin with start <= now < end
on each new request. Refresh stale lists. Expiry cannot recall delivered
bytes. Episodes, artwork and territory rules are outside this channel policy.
Run `python3 -B window_acceptance.py -v` for the populated SQLite upgrade,
editor validation and controlled UTC boundaries on loopback. Test forms
use fixed synthetic dates only. No defaults are applied to editor input.

Using the same local non-staff reader session with both cms.watch and
cms.watch_channels, GET /live/v1/channels.json returns a channels array
of id, name, group and position sorted by position then primary key.
For an example id r27-c1, GET /live/v1/r27-c1/source.json returns
`{"kind":"synthetic-mp4","path":"/live/v1/r27-c1.mp4"}`. Only use the
matching relative path on the pinned origin. Each media request rechecks
access and publication. Missing, unpublished or video-disabled sources
return 404. Missing permission returns 403. Refresh the index after edits.

Run `python3 -B channel_acceptance.py -v` with the PostgreSQL 17 and FFmpeg
prerequisites above. This checks the populated upgrade and loopback HTTP.
All channels share the generated silent file. In the local CMS debug
preview (alpha, P2 off), sign in with the channel-enabled reader and
select القنوات. Filter by group, then tap a tile or press Select.
Refresh after edits. A failed selection reloads the list. A 403 clears
the reader session, including when only channel permission was revoked.
Only a temporary MP4 file reaches the isolated preview player. This
does not change normal Live TV or provide HLS or live encoding.

From the repository root with the route harness prerequisites above:

    flutter test --no-pub --dart-define=VESPER_ALPHA=true --dart-define=VESPER_LOCAL_CMS=true experiments/ramadan/app_route_test.dart --name 'CMS channels'

### Optional channel HLS fixture (server only)

With the channel setup above and local FFmpeg with libx264, start
`R27_VIDEO=1 R27_HLS=1 python3 manage.py serve`. Use the authenticated
reader on the exact 127.0.0.1 host and listening port. For a published
channel ID from the index, GET or HEAD `/live/v1/{id}/hls/index.m3u8`.
Only relative `0.ts` and `1.ts` segments exist. Requests require both
reader permissions and current publication, without query parameters.
Withdrawal blocks new requests but cannot recall bytes already delivered.
The shared four-second silent test pattern is generated locally in a
temporary directory and held in memory. This finite single-quality VOD
playlist leaves the Flutter MP4 source unchanged.

Run `python3 -B hls_acceptance.py -v` in this directory for a disposable
SQLite admin-to-reader test and file-only decode of the HTTP responses.

### Local HLS client check

In the developer reader preview, choose القنوات, enable تجربة HLS and
select a channel. MP4 remains the default. With the HLS fixture disabled
the selection fails closed. No player-side HTTP listener is needed.
The pinned reader GETs the exact playlist above and each segment separately
before playback. Only the fixed playlist and two local TS files (at most
256 KiB each, checked for packet alignment) enter the private temporary
directory. The isolated file controller receives no session headers or
remote URL. Returning or failing removes the directory in a finally block.
A process crash may leave temporary files. Revocation applies to subsequent
HTTP requests, not bytes already staged. This bounded download does not
test progressive playback, native local playlist support or live streaming.

Run the CMS channels Flutter command above with the name filter
`'CMS channels|CSRF enforced'` and run
`flutter test --no-pub experiments/ramadan/channel_hls_test.dart` for
malformed inputs. The route harness enables the server fixture itself.

### Editor desk

After the existing migrations and local account setup, sign in through
`/admin/` as the editor and choose لوحة التحرير. The read-only
`/admin/desk/` requires active staff with series and episode change
permissions. Channel totals and links also require channel change
permission. Existing admin forms still handle all mutations.

Counts cover all rows at page refresh. Episode drafts have no release,
scheduled times are in the future, and publication starts at the UTC
release instant irrespective of advance announcement. The desk shows
up to eight episodes per filter, six newest series with available episode
counts, and the first six channels in display order. Follow list links
for the full collections. Run `python3 -B desk_acceptance.py -v` for
the disposable SQLite and loopback HTTP checks.

### Synthetic series art (0004)

The editor desk links الصور to the series artwork form. Use the pinned
Pillow 13.0.0 (MIT-CMU, JPEG and zlib enabled) in the same local environment
for generation and validation. From this directory run the following,
keeping the private directory outside the checkout:

    generator="$PWD/cms/patterns.py"
    samples=$(mktemp -d)
    (cd "$samples" && python3 -B "$generator")
    echo "$samples"
    python3 manage.py migrate
    python3 manage.py serve

Choose cover.png (640×960) or backdrop.jpg (3840×2160) and confirm the
local generator and GPL-3.0-only terms. The raw CSRF-protected POST accepts
only those two exact generated files (up to 1 MiB each). Different encoder
versions can change bytes. Regenerate locally rather than relaxing checks.
The form replaces a single slot. Arbitrary files, renamed samples, metadata
additions and URL imports are unsupported. The DB stores re-encoded pixels,
slot, series, source and license. Backups include those bytes.

The same reader session can GET /art/r27-s1/cover or /art/r27-s1/backdrop
for series 1 only while an eligible released episode exists. No public media mount or
catalog image URL fields. Withdrawal blocks future reads.
Run `python3 -B art_acceptance.py -v` to exercise upload and retrieval over
loopback with disposable SQLite. No generated files belong in Git.

### Reader artwork

The connected developer shelf requests only the selected series' cover and
backdrop. The reader constructs paths from validated numeric series IDs on
its own loopback origin. A per-session queue serializes image transfers
and decoding. Responses must declare their length (1 MiB maximum per file).
The 3840×2160 JPEG is a source size. Flutter requests output at card width
times device pixel ratio, capped at 960 px for the backdrop and 192 px
for the cover. The native codec may still need intermediate memory.
RawImage handles belong to the selected tile, outside Flutter's shared
image cache. A missing image leaves the local illustration visible.
Refresh to observe withdrawals. Switching selection or closing the shelf
disposes the corresponding images. Previous views cannot be recalled.

With the local PostgreSQL prerequisites, Pillow and the Flutter harness
above, run from the repository root:

    R27_TEST_POSTGRES=1 flutter test --no-pub -j 1 --dart-define=VESPER_ALPHA=true --dart-define=VESPER_LOCAL_CMS=true experiments/ramadan/app_route_test.dart --name 'CMS video from episode|CMS second page|CSRF enforced'

The harness migrates a fresh disposable database through 0004. Set TMPDIR
to a private writable location for cluster data. Its Unix socket remains
in the restricted /tmp directory. Set PREVIEW_DIR to an existing private
directory for optional wide and phone PNG captures.

### Populated artwork migration and recovery

Run `python3 -B art_upgrade.py -v` as an unprivileged user with the
PostgreSQL 17 test prerequisites, pg_dump, pg_restore and Pillow above.
Use a private TMPDIR with room for a disposable cluster and dump. The
socket stays under /tmp with peer authentication and no TCP listener.
The test uses local admin forms to populate 0003 before applying 0004.
It compares content, role flags, direct permissions and audit records,
then uploads both generated samples through the editor endpoint.
It restores a custom-format dump to a second database in the same
cluster and compares stored image digests with authenticated HTTP
responses. A restarted server has a fresh session secret. The test
checks refusal of the previous cookie and withdrawal in the restored
database without modifying the original. This does not simulate moving
a production database or retaining signing secrets across hosts.

### Rolling HLS simulation (server only)

With the existing local channel permissions and a published channel, run
`R27_VIDEO=1 R27_HLS=1 R27_WINDOW=1 python3 manage.py serve`.
Use the authenticated reader on the exact loopback origin to GET
`/live/v1/r27-c1/window/index.m3u8` for channel 1. The separate static
HLS and MP4 endpoints are unchanged. The window advances every two
seconds from module initialization. Restarting resets the sequence.
The three relative segment names use independent MPEG-TS timelines,
so the manifest marks discontinuities and increments their sequence.
There is no ENDLIST, long polling, external input or adaptive ladder.

Each request checks channel publication and reader access before cache
lookup. For slow clients, a removed segment remains addressable for
eight seconds. Older and future numbers return 404 immediately.
A cache miss encodes 48 synthetic frames with a sequence stripe, shared
across test channels. Only seven segments of up to 256 KiB each are
cached in memory. No rolling segment files are created. This bound
excludes FFmpeg, transient buffers and normal CMS audit records.
Encoding blocks the local WSGI worker, with a five-second subprocess
timeout and a retryable 503 response. Already delivered bytes cannot be
recalled. The Flutter staging path still expects the fixed VOD playlist.

Run `python3 -B window_acceptance.py -v` for clock-controlled loopback
HTTP and pipe-only decoding. The clock and encoder timeout are injected
in the test process only. Run `python3 -B hls_acceptance.py -v` to check
the existing static endpoint.

### Reader rolling-window diagnostic

Start the loopback server with the three flags above. In the local developer
reader choose القنوات → بث متجدد تجريبي · فحص فقط → a published channel.
The number shown is the newest complete TS segment received. The diagnostic
checks the exact three-entry manifest every two seconds after completion,
refuses sequence rollback and downloads only the newest segment on change.
It does not fetch intermediate segments after a jump. A failure stops
polling. Select the channel again to retry. Stop, switch mode or channel,
leave the channels screen or sign out to close the dedicated HTTP client.
A permission failure closes the reader session. Already received bytes
cannot be recalled.

Only the pinned reader client holds the session cookie. There is no new
listener, relay, native URL, player handoff or disk staging. The isolated
preview currently opens files, and native URL logging and cancellation
have not been verified on a device. This checks transport and packet
alignment only, without playback or adaptive bitrate claims.

Run from the repository root with the existing local test prerequisites:

    R27_TEST_WINDOW=1 flutter test --no-pub -j 1 --dart-define=VESPER_ALPHA=true --dart-define=VESPER_LOCAL_CMS=true experiments/ramadan/app_route_test.dart --name 'CMS rolling channel probe'
    flutter test --no-pub -j 1 --dart-define=VESPER_ALPHA=true --dart-define=VESPER_LOCAL_CMS=true experiments/ramadan/app_route_test.dart experiments/ramadan/channel_hls_test.dart --name 'CMS channels|CSRF enforced|window '

The first command drives the Django sequence directly in the disposable
SQLite test server. The second covers the existing MP4 and fixed HLS
routes, redirect isolation and malformed or overlapping client requests.

### Flutter reader expiry checks

From the repository root with the local CMS Python environment active:

    R27_TEST_EXPIRY=1 flutter test --no-pub -j 1 --dart-define=VESPER_ALPHA=true --dart-define=VESPER_LOCAL_CMS=true experiments/ramadan/app_route_test.dart --name 'CMS expiry'

Use this flag alone. The three widget tests use the developer preview route,
a disposable SQLite database and loopback Django HTTP. Only the fixture
accepts clock commands over stdin. It checks the last eligible microsecond,
the exclusive end and a fresh session one microsecond later. One authorized
art response is held while the old session closes. The fixture releases it
after login and checks that neither the image nor its shelf reappears.

The player boundary uses a test controller. The rolling mode checks receipt
of segments only. The checks cover stale selections, unchanged mock
preferences and the monitored platform channels, not native rendering,
device storage or revocation of previously delivered data. Explicit refresh
or a new request is required to observe expiry on an idle screen.
