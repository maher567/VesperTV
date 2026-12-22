# Ramadan 2027 Media Hub contract experiment

The Python standard library serves one fictional Arabic show on IPv4 loopback.
Both episodes use one second of generated silent WAV audio. No assets, CMS,
provider accounts, external requests or persistent state are required.
The fixture uses public dummy labels as Authorization values. Anyone with
local access can use them. Never deploy it or supply real credentials.

## Local checks

From this directory with Python 3.12 on PATH, run

    python3 -B -m unittest -v test_adapter

The tests use real loopback HTTP with an ephemeral port and an injected UTC
clock. Episode 1 starts on 2027-02-09 at 18:00 UTC. Episode 2 requires both
an editor schedule action and arrival at 2027-02-10 18:00 UTC. The tests
jump across the boundary without sleeping. They read the catalog again and
reload series metadata. The catalog identifies the show, while the episode
list comes from metadata. Guessed stream and file paths are checked separately.

For manual use run `python3 -B adapter.py` and stop with Ctrl+C. This mode
uses real UTC and forgets the schedule on restart. In another terminal run

    base=http://127.0.0.1:8765
    curl -X POST -H 'Authorization: Bearer fixture-edit' "$base/editor/schedule"
    for path in manifest.json catalog/series/ramadan.json meta/series/r27-demo.json stream/series/r27-e2.json; do
      curl -i -H 'Authorization: Bearer fixture-watch' "$base/$path"
    done
    curl -i "$base/media/r27-e2.wav"

The final request should return 403 even after release. Unknown identities
and the editor cannot read content. The viewer cannot schedule. Before
publication an authorized viewer gets 404 for the hidden episode's stream
and file. Audit events on stderr contain only UTC time, role, an action
from a fixed set and status. This is a demonstration, without durable audit
storage or individual account attribution.

## Existing Flutter client parser

From the repository root with Flutter and dependencies already cached, run

    flutter pub get --offline
    flutter test --no-pub -r expanded experiments/ramadan/client_test.dart

The test invokes `python3 -B experiments/ramadan/adapter.py sample` to
generate JSON at the release instant. MockClient feeds the actual
ArchiveApiService parser for manifest, catalog, meta and stream. It does
not exercise the app's network authentication, caches, UI or playback.
The production Media Hub client does not automatically send these fixture
headers. The WAV endpoint checks authorization again on every request.
There is no claim of end-to-end viewing or a production identity solution.

## Optional isolated Docker check

From this directory, only with a local Docker engine and the base image
already cached, run the following chained commands. Stop on a missing image.

    docker image inspect python:3.12-slim >/dev/null &&
      docker build --pull=false --network=none -t r27-contract:local . &&
      docker run --pull=never --rm --network=none --read-only r27-contract:local

The container runs the four Python tests with internal loopback only.
It publishes no ports and does not include Flutter.
