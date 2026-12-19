# AI Entertainment Engine — Arabic local command foundation

The upstream assistant already provides deterministic commands and optional user-configured AI providers. This pass adds a bounded Arabic grammar for navigation, title search, explicit channel/movie/series playback, player controls, favourites/watchlist listing and today's sports.

- Normalize Arabic command words only (alef forms, diacritics, tatweel); preserve original title arguments. No database migration.
- Reuse existing toolbox and access checks. Sports data uses existing providers and respects the score setting via the existing tool.
- Mark matched Arabic commands localOnly so an execution failure returns the existing tool error instead of retrying through the external AI. Parsing is local; the requested content can still require network access. Unknown commands still follow existing configured AI or playback fallback; this is not a global offline mode or a security boundary.
- Arabic help and response labels, no new SDK, provider, keys or paid service.
- Five parser tests added, not executed here. Device-level tool permissions, speech recognition/TTS, failure fallback integration and Arabic UX must be verified.
- Recommendations, semantic search, watch-history personalization and full assistant privacy audit remain pending. No LLM or recommendation model was added.
