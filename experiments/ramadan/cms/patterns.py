# SPDX-License-Identifier: GPL-3.0-only
"""Two deterministic original geometric samples, only for the local preview."""
from io import BytesIO

from PIL import Image, ImageDraw

SOURCE = "vesper-pattern-v1"
LICENSE = "GPL-3.0-only"
SAMPLES = {
    "cover": ("cover.png", "image/png", "PNG", (640, 960)),
    "backdrop": ("backdrop.jpg", "image/jpeg", "JPEG", (3840, 2160)),
}


def sample(slot):
    _, _, fmt, (w, h) = SAMPLES[slot]
    canvas = Image.new("RGB", (w, h))
    draw = ImageDraw.Draw(canvas)
    for y in range(h):
        draw.line((0, y, w, y), (15 + y * 37 // h, 24 + y * 97 // h, 63 + y * 80 // h))
    x, y, r = w * 2 // 3, h // 3, min(w, h) // 5
    draw.ellipse((x-r, y-r, x+r, y+r), fill="#ffcf84")
    for i, color in enumerate(("#267779", "#154156", "#101d37")):
        level = h * (5+i) // 9
        draw.polygon([(0, level), (w//3, level-r), (w, level+r), (w, h), (0, h)], fill=color)
    output = BytesIO()
    canvas.save(output, fmt, quality=90)
    return output.getvalue()


if __name__ == "__main__":
    import os
    os.umask(0o077)
    for slot, (name, *_) in SAMPLES.items():
        with open(name, "xb") as out:
            out.write(sample(slot))
