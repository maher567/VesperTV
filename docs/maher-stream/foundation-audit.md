# Maher Stream Pro — foundation audit

Status: Arabic preview, not a release. Baseline: b677154c0ce7c4d4f23dac00062db1ad9fcfdbbd.

## Implemented
- Arabic locale and 339 existing UI keys; missing keys use English.
- Sports status vocabulary and ordinal formatting.
- Arabic preview option in Settings and tests for interpolation, fallback, locale, and framework RTL.

## Release gates
- Complete Arabic dictionary, Arabic plural rules, fonts, mixed-direction text, and TV remote focus/navigation testing.
- Replace upstream display name, icons, banners, app identifiers, update endpoints and official pairing/transfer relay before any distribution; retain GPL notices and provide corresponding source.
- Review upstream workflows before enabling CI on the fork (especially publishing and integrations); use read-only test jobs.
- Audit credential storage, log redaction, pairing authentication, TLS verification and parental PIN lifecycle; no security certification claimed.
- Verify Android/Windows builds and run unit/widget tests; no build or runtime verification performed by this commit.
- Use authorized streams and content; open-source player license does not grant media rights.

References: ../../TRADEMARKS.md, ../../LICENSE, ../../pubspec.yaml, ../../.github/workflows/tests.yml.

## Second localization pass
- Expanded translations from actual Home, Settings, player and sports screen call sites.
- English fallback remains intentional; full RTL layout validation and plural forms still pending.
- See [service isolation audit](service-isolation.md) for verified upstream endpoints.
