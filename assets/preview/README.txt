Run bash tool/preview_clip.sh before the alpha debug build. Generated MP4 stays local.
Before flutter test --no-pub test/internal_preview_test.dart, generate the same
silent 20-second FFmpeg testsrc2 clip with bash tool/preview_clip.sh.
Missing media fails this gate. Only the generator and tests belong in Git.

P2 is a standalone offline debug launch from lib/main.dart. It reuses
previewRoute, the catalog and schedule widgets and the isolated file player.
No production startup, Home services, user data import, updater, account
or CMS session. The in-memory adapter uses an inert loopback URI solely
for parsing. Its only supported operations are fixture reads. Episodes
1 and 2 of each series share the generated clip. Episode 3 is an example
future slot. Times are relative to opening the preview, not real releases.

After generating the clip and resolving dependencies, run:
flutter test --no-pub --dart-define=VESPER_ALPHA=true --dart-define=VESPER_P2=true test/internal_preview_test.dart
flutter build apk --debug --target-platform=android-arm64 --split-per-abi --android-project-arg=vesperAlpha=true --android-project-arg=vesperP2=true --dart-define=VESPER_ALPHA=true --dart-define=VESPER_P2=true

Verify the merged APK identity io.github.maher567.streampro.alpha.p2.debug,
no URI filters or requested permissions, disabled backup and the silent
20-second asset before private device testing. Never publish the debug APK.
