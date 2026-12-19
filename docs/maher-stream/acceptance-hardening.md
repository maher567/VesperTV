# Preview acceptance hardening

## Evidence before this commit
- 52666c5815cbc75b0717c4bb2baf90c36ed5e586: Windows job 155973866465 completed successfully, including clean locked build, portable ZIP and every-file verification. Archive: MaherStreamPro-windows-x64-preview-52666c5815cb.zip. SHA-256: 928c19c3a2c843f1af27d3c8e26c57d4df758eaa24bce554fb7a0914b318c8e0. Runner-only file, no upload or download link.
- Same revision: Android build and APK signature check succeeded (155973866113); native tests passed in separate job 155973883474; updater regressions passed in 155973883206. Duplicate native job 155973866402 failed on Maven HTTP 429.
- 9cf89ce: prefetch succeeded but local resolver identified one missing Android 7.1 SDK jar. Include it without removing any test SDK.
- 7706478: 6351 Flutter tests passed, 7 skipped.

## Changes
Native update policy uses an explicit identity comparison (actual PackageManager results, version code, exact current signer set, debug state), with seven pure JVM regression methods. CI runs them after APK compilation. Actual signed/malformed APK fixtures on an Android device remain a separate required acceptance gate. The production updater stays disabled.

The independent Python ZIP verifier checks archive and individual file digests, exact contents, required components, revision, duplicate paths and traversal without extracting the archive. Tests use synthetic ZIPs. CI invokes it against the real Windows bundle. Hashes are integrity metadata, not publisher authentication. No archive distribution or signing.

Arabic: 433 to 1017 entries, +584. New translations cover updating, playlist creation, backup, common playback and settings, sports and assistant. Existing dictionaries are preserved. A source scan counted 970 of 4632 distinct single-line reference keys matched (approximate; Dart audit reports true map coverage). The audit validates placeholders and supports --require-complete to fail when any reference key remains untranslated. Arabic remains a preview, with English fallback. The full catalog is not translated and physical RTL review is still required. No claim of comprehensive completion. New update UI strings remove old executable and weekly-release promises.

All files remain on a draft development branch. No release, no production signing, no public artifact upload and no deployment.
