# SPDX-License-Identifier: GPL-3.0-only
"""Opt-in synthetic clip. No provider, user path or public media directory."""
import os
import re
import subprocess
import tempfile

from django.http import HttpResponse, StreamingHttpResponse

BLOCK = 64 * 1024


def generate():
    large = os.environ.get("R27_LARGE_CLIP") == "1"
    size = "640x360" if large else "320x180"
    output = tempfile.TemporaryFile()
    try:
        subprocess.run([
            "ffmpeg", "-nostdin", "-loglevel", "error", "-f", "lavfi",
            "-i", f"testsrc2=size={size}:rate=24", "-t", "8" if large else "4", "-an",
            "-c:v", "libx264", "-threads", "1", "-pix_fmt", "yuv420p",
            "-crf", "10" if large else "23",
            "-movflags", "frag_keyframe+empty_moov", "-f", "mp4", "pipe:1",
        ], stdout=output, timeout=20, check=True)
        return output
    except BaseException:
        output.close()
        raise


CLIP = generate() if os.environ.get("R27_VIDEO") == "1" else None


def interval(value, size):
    """One inclusive byte range. Reject malformed or multipart bytes."""
    match = re.fullmatch(r"bytes=([0-9]*)-([0-9]*)", value, re.ASCII | re.I)
    if not match:
        return None
    left, right = match.groups()
    # Saturate oversized decimal positions without unbounded int parsing.
    def position(digits):
        digits = digits.lstrip("0") or "0"
        return size if len(digits) > len(str(size)) else int(digits)

    if left:
        start = position(left)
        end = min(position(right), size - 1) if right else size - 1
    elif right:
        start, end = max(0, size - position(right)), size - 1
    else:
        return None
    return (start, end) if start <= end else None


def chunks(fd, start, length):
    # Independent offsets even when two requests read the same descriptor.
    while length:
        block = os.pread(fd, min(length, BLOCK), start)
        if not block:
            raise OSError("Incomplete synthetic clip")
        yield block
        start += len(block)
        length -= len(block)


def deliver(request):
    """Called only after the reader and publication checks."""
    fd = CLIP.fileno()
    size = os.fstat(fd).st_size
    headers = {"Accept-Ranges": "bytes"}
    start, end = 0, size - 1
    status = 200
    value = request.headers.get("Range", "").strip()
    # HEAD ignores Range. Without a validator If-Range requires a full GET.
    if (request.method == "GET" and "If-Range" not in request.headers
            and value.partition("=")[0].lower() == "bytes"):
        span = interval(value, size)
        if span is None:
            headers.update({"Content-Range": f"bytes */{size}", "Content-Length": "0"})
            return HttpResponse(status=416, headers=headers)
        start, end = span
        status = 206
        headers["Content-Range"] = f"bytes {start}-{end}/{size}"
    length = end - start + 1
    headers["Content-Length"] = str(length)
    if request.method == "HEAD":
        return HttpResponse(content_type="video/mp4", headers=headers)
    return StreamingHttpResponse(chunks(fd, start, length), status=status,
                                 content_type="video/mp4", headers=headers)
