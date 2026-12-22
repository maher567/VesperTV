# Local HLS event probe

From the project root with the existing cached Flutter SDK/dependencies, Python 3,
FFmpeg with libx264 and seg_max_retry, and ffprobe on PATH, run

    flutter pub get --offline
    python3 -B experiments/local_hls/check.py

The script generates six seconds of moving test patterns (12 fps, no audio)
at two sizes in a temporary directory. ffprobe counts decoded frames in both
local renditions. A single Flutter test passes the exact loopback master URL
through VesperTV's streamController and checks dataSource and formatHint.
The query output_format=hls deliberately requests the explicit HLS path.
No platform player is initialized by that test.

A separate FFmpeg process opens the same master on 127.0.0.1. Each EVENT
playlist starts with three one-second segments, grows every second and
ends at six. The first video stream is selected explicitly. FFmpeg allows
one segment retry. The server closes the first high4.ts connection before
sending response bytes. The check requires a later request for that segment,
delivery of high5.ts, 72 output frames and a successful process exit.
The HTTP server stops and temporary media are discarded on exit.

## Observed on Linux with FFmpeg 7.1.5

One run on the base 3f953fcae1111f13e4f53d90eca35e4fa36b21e2 plus this experiment

    high h264 640x360 72 frames
    low  h264 320x180 72 frames
    Flutter route test 1 passed
    exit 0 frames 72.0 served high0.ts low0.ts high1.ts high2.ts high3.ts high4.ts high5.ts
    first decoded frame ms 107
    disconnect ms 2147
    request retry delta ms 0.38

Monotonic timing starts just before spawning FFmpeg, after encoding and Flutter
checks. The first-frame sample includes process start, loopback HTTP, decoding,
scaling and receipt of one 64x36 grayscale frame on stdout. The retry interval
measures arrival of the next request at the server, not time to resume display.
There is no real-time playout clock or simulated extended outage. A request
for low0.ts during probing does not demonstrate adaptive switching.

## Application boundaries

* Android controller creation and explicit HLS flag are in
  lib/services/playback_service.dart (384, 1084, 3449–3476, 3523–3534).
  The platform plugin maps HTTP_LIVE to APPLICATION_M3U8 in
  third_party/video_player_android/android/src/main/java/io/flutter/plugins/videoplayer/HttpVideoAsset.java
  (121–133).
* The desktop media_kit path runs from lib/screens/desktop_player_screen.dart
  (2242–2300) to lib/services/desktop_stream_setup.dart (872–925) and
  player.open(Media(...)). Linux needs system libmpv (pubspec.yaml 73–74).

This environment lacks libmpv, an Android emulator/system image and an attached
test device. FFmpeg results measure only that standalone decoder with the
listed options. No native player, rendered UI, automatic quality switching,
audio, DASH, browser or 4K behavior has been verified.
