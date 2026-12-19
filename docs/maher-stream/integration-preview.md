# Integrated local preview candidate

This branch is the cumulative candidate (all earlier staged changes are ancestors): Arabic foundation, cinema theme, Home/search/sports, diagnostics, Arabic local commands, stability, build validation, independent identity, relay boundary, Android package, and backend readiness.

Latest integration changes:
- Distinct release/alpha/debug Android schemes and application IDs, per-application signature permissions, debug search authority. No original scheme accepted at Dart title/play/YTM boundaries. Tests cover generated links and four variant identities.
- Replaced bundled remote icon and logo source art; new adaptive vector layers and compatibility aliases replace legacy raster resources. Kept historical resource names where needed to prevent source/API breakage. Web icons and metadata changed; web build and Apple/Linux/tvOS branding remain unverified. Do not redistribute inherited companion app or docs logos.
- Reproducible generator, targeted regressions, full test suite, build and APK metadata/signature checks, local-only backend tests.
- Windows ZIP packaging records source revision, individual file checksums and archive SHA-256, with GPL and trademark notices. No release, upload or distribution. Run in PowerShell from the candidate checkout after Flutter 3.47.9 is installed: `powershell -ExecutionPolicy Bypass -File tools/maher_build/package-windows.ps1`. The output is under build/maher-preview. This script checks for tracked changes and never silently overwrites a previous archive. A successful build/ZIP is not proof of device playback or performance.

Release gates still open: verify full CI for this exact commit, physical device playback and D-pad/RTL/accessibility, clean install and co-install, remaining branding strings/assets and upstream integrations, no unsafe redirects, companion migration/signing, independent TLS relay deployment and end-to-end testing, performance measurements, licensing and release provenance. No final release or real-server deployment is authorized by this branch.
