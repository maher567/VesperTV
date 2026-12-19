# Preview build validation

Branch: chore/preview-build-validation. Based on development commit b6858c8. This branch is separate so the full Flutter suite can finish on the development branch without cancellation.

The preview workflow performs real Windows x64 release-mode compilation, ARM64 debug APK compilation, and native player tests. It checks output presence and hashes, but uploads no binaries, publishes no releases, and uses no release signing credentials. Existing name/icon, package/desktop identity and relay isolation are incomplete; distribution remains blocked by TRADEMARKS.md and release gates.

Native run 50543171882 encountered HTTP 429 on repo1.maven.org when Robolectric fetched android-all-instrumented. Set the runtime resolver to the canonical Maven Central URL and cache instrumented jars. No bypass of tests or checksum verification. Actual results must confirm whether this resolves the failure.

Do not merge until the development suite and this branch's build checks have been reviewed.
