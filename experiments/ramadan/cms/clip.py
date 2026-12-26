# SPDX-License-Identifier: GPL-3.0-only
"""Opt-in synthetic clip, no input file or provider."""
import os
import subprocess


def generate():
    return subprocess.check_output([
        "ffmpeg", "-nostdin", "-loglevel", "error", "-f", "lavfi",
        "-i", "testsrc2=size=320x180:rate=24", "-t", "4", "-an",
        "-c:v", "libx264", "-threads", "1", "-pix_fmt", "yuv420p",
        "-movflags", "frag_keyframe+empty_moov", "-f", "mp4", "pipe:1",
    ], timeout=15)


CLIP = generate() if os.environ.get("R27_VIDEO") == "1" else None
