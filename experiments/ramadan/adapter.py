# SPDX-License-Identifier: GPL-3.0-only
import io
import wave
MANIFEST = dict(id="local.r27", version="1.0.0", name="رمضان 2027",
                resources=["catalog", "meta", "stream"], types=["series"],
                idPrefixes=["r27-"], catalogs=[
                    dict(type="series", id="ramadan", name="مسلسلات رمضان")])


def silence():
    buffer = io.BytesIO()
    with wave.open(buffer, "wb") as audio:
        audio.setparams((1, 1, 8000, 0, "NONE", ""))
        audio.writeframes(bytes([128]) * 8000)
    return buffer.getvalue()
