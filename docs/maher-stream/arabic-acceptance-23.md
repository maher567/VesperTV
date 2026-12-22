# Arabic and updater acceptance 23

Previous verified candidate 626c0f7: run 50550852291 succeeded on Windows, Android, native player. Android app identity policy JVM tests passed in job 155979442699. Windows independent archive verification passed in job 155979442805: 55 declared payload files, MaherStreamPro-windows-x64-preview-626c0f7fc7e8.zip, SHA-256 add80899c91ea3db3dd81800db2cffe6cd699deb544446639309370215b4a5db. This runner file was not uploaded. The full Flutter suite for prior commit 52666c5 passed 6361 tests, 7 skipped. Candidate 626c0f7 focused tests and ZIP fixtures also passed; its full suite was still running when these notes were recorded.

Arabic dictionary 1017 -> 1766 entries (+749). 1718 of 4632 distinct single-line reference keys matched in static scan, approximately 37.1% (Dart coverage audit provides exact map totals). Translations cover guides, sports, search, profiles, transfer, sources, genres, media tracking, recordings and error states. Preserve placeholders and suppress English plural suffix only in translated Arabic plural-number labels. English fallback remains intentional. This is not comprehensive localization.

Updater single-flight guard across instances, separate .part path, stale ready-file removal before network, 90-second inactivity limit and same-directory rename after size/digest checks. New test covers competing downloads and hidden partial bytes. All normal production downloads still require the independent release policy; no updater enabled. Native verification of actual signed APK fixtures on real devices, key custody and production signing remain outstanding.

Fresh CI on this cumulative candidate is required. No merge, distribution, or server deployment.
