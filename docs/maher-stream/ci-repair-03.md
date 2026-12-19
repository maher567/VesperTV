# CI repair 03

Development run 50494129571: 6334 passed, 7 failed, 7 skipped. Analyzer and native tests passed.
Main run 50493195321: 6310 passed, 1 failed, 7 skipped. The event date test failed on both branches. Six Home card tests failed only on development because newly introduced palette reads reached an uninitialized late field.

Repair:
- Default palette before initialization matches the existing fresh-install palette; saved viewer palette still wins at init/reload.
- Use UTC date-only values to count local calendar days without DST-hour truncation.
- Make tomorrow fixture depend on local calendar day, add a two-day case and a pre-init palette regression.
- Run targeted tests before full suite, and calendar tests in a second timezone.

No assertion removed, no failing test disabled. CI must confirm the repairs. No release or merge to main.
