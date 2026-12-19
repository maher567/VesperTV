# Universal Content Engine — search integration, pass 1

The existing SearchScreen already queries visible IPTV channels, catalog films and series, EPG programmes, and enabled Media Hub sources. Existing provider identity deduplication, visibility filters, source choice and playback paths remain in place.

Implemented:
- Query/viewer/generation scope for asynchronous catalog, programme and Media Hub replies.
- Clear old catalog/programme rows when applying a new query; suppress result rows if the viewer changes before a new query is applied.
- Stable Media Hub relevance ordering after existing identity merge: exact folded title first, then existing matching tiers; provider aliases remain present.
- No new source requests, credentials, streams, schema changes or cross-provider title merges.
- Error logging for queued search requests uses only the exception type.
- Arabic search and sorting labels.

Tests added for scope matching and relevance. Flutter tests and integration/device checks are not yet executed. The scope is a UI stale-response guard, not a security boundary. Viewer remount, visibility changes, playback authorization, provider failures, and old focus/cache state need integration tests. Existing SQLite search_name indexes are intentionally unchanged; Arabic diacritic normalization requires a coordinated index migration. Music, news and sports cross-category search and a shared cache service remain future work.
