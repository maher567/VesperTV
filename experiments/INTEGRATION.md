# Ramadan loopback preview

This worktree combines only the experiment directories from 740b1c0e and
f2ebb62b on 3f953fca. The static design in ramadan_home/main.dart remains a
separate reference. Use ramadan_home/connected.dart for the data-backed entry.
It shares the theme, RiverNight painter and RemoteTile with the design.
Progress and future episode hints are omitted because the API does not return them.

From the repository root with cached packages, Flutter and Python 3 available:

    flutter pub get --offline
    flutter test --no-pub -r expanded experiments/ramadan_home/connected_test.dart
    dart analyze experiments/ramadan_home

For the actual Flutter raster set PREVIEW_DIR to an existing output directory
when running the test. The font paths in capture_fonts.dart require Noto Sans
Arabic, DejaVu Sans and the Flutter SDK material icon font on Linux.

The test starts scenario.py on an ephemeral IPv4 loopback port. Its stdin
controls the clock and revokes the synthetic viewer. There is no HTTP clock
control. The fixture schedules episode two with the editor identity. The
viewer client uses only GET, disables redirects, bypasses HTTP proxies for
loopback and rejects other origins. The test binding allows real HTTP for
this test file. No player is created. The server checks the exact sequence
of manifest, catalog, metadata and denied requests. No stream or media is
requested. The probe verifies initial empty state, loading, manual refresh at
T-1 second and T, RTL first-card focus, Left, OK, dialog return, and clearing
the prior results on refresh with a revoked viewer (403). The capture is
taken at T with episode two focused.

For an optional same-host desktop run, start python3 -B experiments/ramadan/adapter.py
and use flutter run --no-pub -t experiments/ramadan_home/connected.dart
on the same machine. Manual mode follows actual UTC and the schedule action
described in ramadan/README.md. Before first release an empty shelf is expected.
Only the widget test was run here. Do not expose this fixture to a network.
Public test labels do not authenticate production viewers. There is no
push update, persisted CMS, entitlement monitoring, production cache,
production app navigation, player integration or video rendering.
