# Maher Stream Pro — release gates and backend isolation

## Current decisions
Reuse the existing GPL relay (tools/pair_relay) before adding PostgreSQL or Redis. It already implements encrypted pairing, transfer vault, conditional sync, device slots and play-on-TV. This is not a deployed backend. Do not deploy the upstream assetlinks, log webhooks or identity unchanged.

This pass disables normal release checks/history by default, points them to this fork, and rejects non-fork initial release asset URLs. Injected API clients remain available for existing unit tests. This does NOT validate signatures, redirects, generic add-on downloads, rollback policy or installer identity. Do not set MAHER_ENABLE_UPDATES=true until these are resolved.

MAHER_PAIR_RELAY has no upstream default. The phone pairing UI/poll and log sending are guarded by the independent HTTPS root check. Other consumers of kPairRelayBase now receive an empty base unless configured; their error handling, sync/transfer UI and any hard-coded upstream endpoints still need audit before enabling remote features. Local Wi-Fi pairing is retained. No relay, credentials, signing keys or domain provisioned.

## Required verification (before merge)
1. GitHub Actions: existing tests.yml is present in source, but workflow API returned 404 and branch runs = 0. Review inherited publishing/automation workflows before enabling Actions. Do not enable release jobs or secrets yet.
2. Use the Flutter version pinned by the repository CI (verify SDK availability), flutter pub get, flutter analyze --no-fatal-infos, flutter test. Run native Gradle tests per tests.yml and relay tests: python -m unittest discover -s tools/pair_relay -p 'test_*.py' -v.
3. Fix all build/test failures and test Android/Windows, RTL, profile switching, player reconnection and source authorization. Run dependency and license inventory (including third_party).
4. Set independent app identifiers, brand, deep links, signed updates, relay TLS and operator-controlled retention/monitoring. Test unauthorized sync, rate limits, expiry, backups and restore.
5. Measure playback, startup and search performance on representative devices and constrained networks. Publish only signed verified artifacts after review.

No performance, security certification, release readiness or world's-best claim is made. Tests added in this pass have not been executed.
