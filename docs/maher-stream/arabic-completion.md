# Arabic catalog completion — Update 24

- 2,914 newly translated reference keys; 4,680 Arabic entries overall.
- 4,632/4,632 applicable reference keys: 4,536 common and 96 optional stream-service keys; 48 additional fork entries.
- Static verification: no duplicate keys, empty translations or mismatched interpolation placeholders. Other mature catalogs match this reference; Polish/Ukrainian-only plural-form keys are not Arabic lookup keys.
- Optional stream strings remain separated in accordance with the existing App Store lookup policy.
- A mandatory CI coverage audit and regression tests prevent missing entries and incorrect partitioning. The previous update-channel test expected retired weekly-release copy; its assertions now match the intended independent preview policy.

Scope: catalog coverage is complete, not proof of every rendered screen or of Arabic linguistic quality on physical devices. Native/HTML text, dynamic provider data, right-to-left layouts, wrapping, fonts and remote-control navigation still require visual acceptance testing. Unknown/new keys continue to fall back to English. No binaries released; no production merge.
