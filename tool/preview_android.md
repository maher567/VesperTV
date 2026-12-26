# Android preview P1

Use Flutter 3.47.9, the repository Android build prerequisites and FFmpeg with
libx264. From a clean worktree, run

```sh
flutter pub get
bash tool/preview_clip.sh
flutter test --no-pub test/internal_preview_test.dart
flutter build apk --debug --target-platform android-arm64 --split-per-abi --android-project-arg=wireguardAbis=arm64-v8a --android-project-arg=vesperAlpha=true --dart-define=VESPER_ALPHA=true
```

Keep the generated clip and debug APK private. The fixture is a 20-second silent
test pattern. The artwork is the original RiverNight scene from the Ramadan
prototype. No CMS, server, account, schedule or publisher is required for the
fixture. The preview route is shown on alpha Android debug startup and in Home.
Dismiss any onboarding first. Select الحلقة ١ · المفتاح and use Back to return.

Verify the package ends in .alpha.debug and uses maherstream-alpha-debug. Test
only on a disposable device profile. Check the separate app data and disabled
BackupStore before using alongside any other variant. Do not uninstall existing
builds. Device playback, focus, isolation and offline startup require device
verification. No production signing or updater is part of this procedure.
