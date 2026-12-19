# Advanced Sports Center — pass 1

The existing SportsScreen already supports schedules, teams, standings, reminders, channel matching, guide/cards, and multiview. This pass adds a read-only daily event overview to the Maher Cinema/OLED tool row. No new requests or dependencies.

- Count live, pre and post events in the selected day's loaded list; no future/team rows or scores in the summary.
- Deduplicate only identical league/event/start keys; do not merge different leagues or infer cross-provider identity.
- Hide counts during loading or an explicit schedule error; partial provider coverage may still mean incomplete counts.
- Preserve existing controls and focus nodes, hide-scores behavior, channel matching and playback. Overview is inside the existing horizontal scroller.
- Translate verified league names at selected display sites, including AFC and CAF competitions. Short names and other screens remain unchanged.
- Unit and widget tests added; not run here.

Arabic domestic leagues, additional adapters, live alert reliability and dashboard/device testing remain pending. ESPN's upstream adapter uses an unofficial API; coverage and authorization for any new provider must be verified before adding it. Metadata does not confer streaming rights.
