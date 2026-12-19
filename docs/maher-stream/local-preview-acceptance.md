# Local preview acceptance checklist

Candidate: use a commit from the cumulative verified-preview line that has passed the relevant CI. Do not copy upstream credentials, install old companion APKs, or enable automatic updates.

## Windows
1. Confirm Flutter 3.47.9 and run flutter doctor -v. From the existing clone, fetch only the approved candidate branch; never delete the clone. Ensure git status is clean before switching.
2. Run PowerShell from the approved checkout: powershell -ExecutionPolicy Bypass -File tools/maher_build/package-windows.ps1. Check ZIP and .sha256 in build/maher-preview. Extract the entire ZIP into a new directory. No installer registration is needed.
3. Compare the archive's Get-FileHash -Algorithm SHA256 with its sidecar. Verify preview-manifest.json revision is the approved SHA. Start MaherStreamPro.exe only after verification.
4. Fresh launch, Arabic/English switching, RTL search and settings, keyboard navigation, window resize, minimize/restore, exit and restart.
5. Import a small authorized M3U fixture; test live and VOD start, seek, subtitles/audio tracks where available, network interruption/recovery, and removal. Do not publish playlist URLs or credentials in logs.
6. Record cold launch, time to first frame, memory after idle and after 30 minutes playback, and any crashes. Use identical input and device for comparisons; no performance claim without baseline.

## Android debug
1. Use the build for io.github.maher567.streampro.debug, not an inherited APK. Check apksigner verify and application ID; debug signing does not establish a production publisher.
2. On a test device, verify a fresh install and coexistence with other variants. Open maherstream-debug links, check TV D-pad, Arabic RTL, playback, lifecycle resume, and uninstall/reinstall if acceptable.
3. Confirm no remote relay, external AI connector or update feed works when unconfigured. Native self-update signature/version/package tests require deliberately prepared APK fixtures and independent signing; do not enable production updates yet.

## Record
Exact commit, platform and version, device RAM, media codec/resolution, pass/fail for each item, timestamps and redacted diagnostic output. A cloud compile is not a successful physical playback test. No public release, no production key, no external relay deployment.
