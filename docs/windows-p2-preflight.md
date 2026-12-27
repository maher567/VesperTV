# Windows P2 offline preview — blocked before native launch

Source baseline cf94ab62793d2dc87321a6e87947f51109126465. Use only a disposable
local Windows account and synthetic data. No packaging, CI, installer,
registration, release, updater or signing. Do **not** run today's Windows
app with the Android P2 flags expecting isolation.

## Why a Dart switch alone fails

- windows/runner/main.cpp:19–54 handles --background and opens the stable
  tray mutex before Dart starts. It can foreground another process and exit.
  desktop_tray.h:21, win32_window.cpp:19 and main.cpp share the mutex,
  window class and caption. flutter_window.cpp:28 constructs DesktopTray.
  desktop_tray.cpp:18–66,163 controls HKCU Run value MaherStreamPro,
  including deletion, and creates the mutex.
- windows/CMakeLists.txt:7 names the executable. runner/Runner.rc:92–99
  still identifies both CompanyName and ProductName as Maher Stream Pro.
  path_provider_windows 2.3.0 (path_provider_windows_real.dart:119–128,
  208–219) uses both sanitized fields beneath Roaming and Local AppData
  for support and cache. shared_preferences_windows 2.4.1:340 uses support.
  Renaming an EXE alone leaves shared preferences, vesper_epg.db
  (epg_database.dart:53) and persistent_image_cache.dart:87 at risk.
  backup_service.dart:119–121 also uses Documents/VesperTV outside AppData.
- lib/main.dart:203 returns early only when kOfflineP2 AND previewEnabled.
  lib/utils/alpha_build.dart:14–26 and lib/screens/ramadan_preview.dart:17–21
  make that route Android debug only. On Windows the normal AppLog and
  reset path, desktop preferences, Home, music server/tray and automatic
  backup remain reachable (main.dart:207–216,284,1750–1769,2442,3319).
  app_update_service.dart:193 suppresses a check in alpha, not the boot path.
  Avoid all normal services including pairing, playlist editor and music
  server (phone_pairing_service.dart:281, playlist_editor_server.dart:112,
  music_server/music_server.dart:238), which can bind wildcard addresses.

## Runnable preflight now

In a fresh disposable checkout with approved dependencies already cached,
Flutter, Git Bash, FFmpeg with libx264 and ffprobe available, run from root:

```bash
set -eu
test ! -e assets/preview/harbor.mp4
git check-ignore -q assets/preview/harbor.mp4
sh tool/preview_clip.sh
test "$(ffprobe -v error -show_entries stream=codec_name,width,height,duration,nb_frames -of csv=p=0 assets/preview/harbor.mp4)" = 'h264,640,360,20.000000,480'
flutter test --no-pub -j 1 --dart-define=VESPER_ALPHA=true --dart-define=VESPER_P2=true test/windows_p2_preflight_test.dart
```

Require two passes. The first locks the current Android-only entry guard.
The second mounts OfflineShelf directly under a Windows Flutter target,
checks RTL, schedule, keys and confirmation, and compares bundled bytes to
the generated file at a test callback. No native runner or decoding here.

## Minimum future implementation on an approved Windows host

1. Use a separate worktree/build directory and a dedicated debug entry
   lib/main_windows_p2.dart with an explicit VESPER_WINDOWS_P2=true flag.
   Pair it with an **off by default** native Debug-only CMake option
   VESPER_WINDOWS_P2. Require a matching private runner marker before Dart
   starts the shelf. Reject mismatches in either direction before any tray
   lookup or stable startup. A preview binary must never fall back to Home.
   Leave the normal target, Android gate and registry values unchanged.
2. For that target only, use MaherStreamProP2.exe, CompanyName VesperTVPreview,
   ProductName RamadanP2, distinct OriginalFilename, class VESPER_P2_WINDOW
   and visible caption معاينة رمضان · P2. Disable tray construction, Run key
   access, background mode and all stable singleton/foreground handling.
   Reject --background. If needed use a separate Local\\VesperP2 guard.
3. Initialize WidgetsFlutterBinding and MediaKit.ensureInitialized() explicitly
   (normal main.dart:275 is skipped). Reuse the RTL offline shelf and local
   file action without enabling developer login or normal Home. The catalog
   URI 127.0.0.1:8765 is parsed in memory only. Keep backups, restore, export,
   updates, user DB/cache, sync, accounts, network and protocol handlers off.
   ramadan_preview.dart:71–90,157–222 copies the bundle into unique temp
   storage and uses newDesktopPlayer, desktopVideoController and a file URI,
   then disposes the player before best-effort deletion. Check mpv cache,
   settings and logs on disk. Require no shared profile/config or disk cache.
4. Only after implementing and reviewing those gates, propagate the native
   option explicitly in the Windows build wrapper. Dart defines alone do
   not set CMake options. Proposed Dart side (not runnable on this head):
   `flutter build windows --debug --no-pub -t lib/main_windows_p2.dart --dart-define=VESPER_WINDOWS_P2=true`.
   Stop on missing SDK, plugin, local DLL or unapproved download.

## Windows acceptance before any handoff

Use a clean build output. In PowerShell, before launching anything:

```powershell
$ErrorActionPreference = 'Stop'
$apps = @(Get-ChildItem build/windows -Recurse -File -Filter MaherStreamProP2.exe)
if ($apps.Count -ne 1) { throw 'Expected one preview executable' }
$app = $apps[0]
$v = $app.VersionInfo
if ($v.CompanyName -cne 'VesperTVPreview' -or $v.ProductName -cne 'RamadanP2' -or
    $v.OriginalFilename -cne $app.Name) { throw 'Identity mismatch' }
$asset = Join-Path $app.DirectoryName 'data/flutter_assets/assets/preview/harbor.mp4'
if ((Get-FileHash $asset).Hash -ne (Get-FileHash assets/preview/harbor.mp4).Hash) {
  throw 'Clip mismatch'
}
Get-FileHash $app.FullName
```

- Record actual EXE path, version, hash, loaded mpv DLL path and visible
  caption. Check both missing/mismatched flags fail closed. Test first with
  a synthetic stable tray active, then fully exited. Check PID, foreground
  window and class. P2 must open independently in both cases.
- Compare before/after hashes and trace file/registry access by PID for
  stable Roaming/Local AppData, Documents/VesperTV, temp, Run key and mpv
  profile. No stable reads/writes, startup changes, import or shared DB.
  Check TCP/UDP owners and traffic during startup, playback and exit.
  Account for Flutter debug VM loopback separately. Reject service listeners,
  remote traffic or a debug service exposed beyond loopback.
- Offline, select a series and episode with mouse and keyboard. Verify RTL
  schedule, 20 seconds of visible silent motion, Back, completion, retry
  after missing media, repeat and close. Inspect temp cleanup and handles.
  Recheck stable launch and unchanged synthetic history. Stop on any failure.
