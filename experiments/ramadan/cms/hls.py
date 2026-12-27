# SPDX-License-Identifier: GPL-3.0-only
"""Fixed loopback test pattern. No request-derived filesystem paths."""
import os
import subprocess
import tempfile
from pathlib import Path

from django.http import HttpResponse


def generate():
    with tempfile.TemporaryDirectory(prefix="r27-hls-") as directory:
        subprocess.run([
            "ffmpeg", "-nostdin", "-loglevel", "error", "-f", "lavfi",
            "-i", "testsrc2=size=320x180:rate=24", "-t", "4", "-an",
            "-c:v", "libx264", "-threads", "1", "-pix_fmt", "yuv420p",
            "-g", "48", "-sc_threshold", "0", "-f", "hls", "-hls_time", "2",
            "-hls_playlist_type", "vod", "-hls_segment_filename", "%d.ts", "index.m3u8",
        ], cwd=directory, check=True, timeout=20)
        root = Path(directory)
        playlist = (root / "index.m3u8").read_text("ascii")
        if [s for s in playlist.splitlines() if not s.startswith("#")] != ["0.ts", "1.ts"]:
            raise ValueError("Unexpected test pattern segments")
        # Publish only our fixed tags and names, never arbitrary playlist directives.
        return {name: (root / name).read_bytes() for name in ("0.ts", "1.ts")}


SEGMENTS = generate() if os.environ.get("R27_HLS") == "1" and os.environ.get("R27_VIDEO") == "1" else {}
PLAYLIST = b"""#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:2
#EXT-X-MEDIA-SEQUENCE:0
#EXT-X-PLAYLIST-TYPE:VOD
#EXTINF:2.000,
0.ts
#EXTINF:2.000,
1.ts
#EXT-X-ENDLIST
"""


def deliver_hls(request, asset):
    if not SEGMENTS:
        return HttpResponse(status=404)
    if asset == "index.m3u8":
        data, mime = PLAYLIST, "application/vnd.apple.mpegurl"
    else:
        data, mime = SEGMENTS[asset], "video/mp2t"
    return HttpResponse(data if request.method == "GET" else b"", content_type=mime,
                        headers={"Content-Length": str(len(data))})
