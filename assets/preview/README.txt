Run bash tool/preview_clip.sh before the alpha debug build. Generated MP4 stays local.
Before flutter test --no-pub test/internal_preview_test.dart, generate the same
silent 20-second FFmpeg testsrc2 clip with bash tool/preview_clip.sh.
Missing media fails this gate. Only the generator and tests belong in Git.
