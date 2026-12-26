#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
ffmpeg -nostdin -loglevel error -y -f lavfi -i testsrc2=size=640x360:rate=24 \
  -t 20 -an -c:v libx264 -profile:v baseline -pix_fmt yuv420p -movflags +faststart assets/preview/harbor.mp4
