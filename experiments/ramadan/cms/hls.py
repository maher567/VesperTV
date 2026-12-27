# SPDX-License-Identifier: GPL-3.0-only
"""Fixed loopback test pattern. No request-derived filesystem paths."""
import os
import subprocess
import tempfile
from pathlib import Path
from functools import lru_cache
from time import monotonic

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


# Each independent encode starts its own MPEG-TS timeline. Keep removed
# segments available for one playlist duration plus one segment.
WINDOW = 3
GRACE = WINDOW + 1
START = monotonic()


def sequence():
    return int((monotonic() - START) // 2)


def playlist(first):
    lines = ["#EXTM3U", "#EXT-X-VERSION:3", "#EXT-X-TARGETDURATION:2",
             f"#EXT-X-MEDIA-SEQUENCE:{first}", f"#EXT-X-DISCONTINUITY-SEQUENCE:{first}"]
    for number in range(first, first + WINDOW):
        lines.extend(["#EXT-X-DISCONTINUITY", "#EXTINF:2.000,", f"{number}.ts"])
    return ("\n".join(lines) + "\n").encode("ascii")


@lru_cache(maxsize=WINDOW + GRACE)
def segment(number):
    # Numeric sequence from the server window only. A binary stripe makes
    # each picture distinct without a font, filesystem input or network.
    filters = [f"hue=h={number * 47 % 360}"]
    for bit in range(34):
        if number & (1 << bit):
            filters.append(f"drawbox=x={bit * 9}:y=0:w=7:h=12:color=white:t=fill")
    data = subprocess.check_output([
        "ffmpeg", "-nostdin", "-loglevel", "error", "-f", "lavfi",
        "-i", "testsrc2=size=320x180:rate=24", "-vf", ",".join(filters),
        "-frames:v", "48", "-an", "-c:v", "libx264", "-threads", "1",
        "-pix_fmt", "yuv420p", "-g", "48", "-sc_threshold", "0",
        "-f", "mpegts", "pipe:1",
    ], timeout=5)
    if not data or len(data) > 256 * 1024 or len(data) % 188:
        raise ValueError("Invalid local segment")
    return data


def deliver_hls(request, asset, *, rolling=False):
    if not SEGMENTS:
        return HttpResponse(status=404)
    if rolling and os.environ.get("R27_WINDOW") != "1":
        return HttpResponse(status=404)
    first = sequence() if rolling else 0
    if asset == "index.m3u8":
        data, mime = playlist(first) if rolling else PLAYLIST, "application/vnd.apple.mpegurl"
    elif rolling:
        number = int(asset[:-3])
        if number < first - GRACE or number >= first + WINDOW:
            return HttpResponse(status=404)
        try:
            data, mime = segment(number), "video/mp2t"
        except (OSError, subprocess.SubprocessError, ValueError):
            return HttpResponse(status=503)
    else:
        data, mime = SEGMENTS[asset], "video/mp2t"
    return HttpResponse(data if request.method == "GET" else b"", content_type=mime,
                        headers={"Content-Length": str(len(data))})
