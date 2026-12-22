# VesperTV Ramadan Home preview

From the repository root, use the existing Flutter project and cached dependencies.

    flutter pub get --offline
    flutter run --no-pub -t experiments/ramadan_home/main.dart
    flutter test --no-pub experiments/ramadan_home/home_test.dart
    dart analyze experiments/ramadan_home

For PNG captures on Linux with Noto Sans Arabic regular/bold and DejaVu Sans
bold installed at the paths in home_test.dart, set FLUTTER_ROOT to the SDK
directory and run

    mkdir -p /tmp/home-preview
    PREVIEW_DIR=/tmp/home-preview flutter test --no-pub experiments/ramadan_home/home_test.dart

The widget test rasterizes the root RepaintBoundary at 1280×720 (1.5x)
and 390×844 (2x). The TV capture follows Down and Left from Continue.
OK, Enter or tap opens a local details dialog. Dismiss via the return button.
Pass ShelfState.loading or ShelfState.empty to RamadanApp to preview other states.

This isolated screen borrows the Maher Cinema colors in lib/utils/constants.dart
and lib/utils/tv_theme.dart. Platform typography applies outside the capture
harness. Artwork is procedural. All episode data, times and progress are
illustrative. No backend, player, production navigation or user settings are connected.
