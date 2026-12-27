# SPDX-License-Identifier: GPL-3.0-only
"""Standalone synthetic image uploads using the same raw POST as the desk."""
import os
import secrets
import subprocess
import sys
import tempfile
import unittest
from io import BytesIO
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import Request

from PIL import Image, PngImagePlugin

from acceptance import PATTERN, Browser, server
from cms.patterns import LICENSE, SAMPLES, SOURCE, sample

EDIT = "/admin/desk/series/1/art/"
READ = "/art/r27-s1/"


class UploadChecks:
    def post(self, actor, slot, body, status, **extra):
        name, mime, _, _ = SAMPLES[slot]
        csrf = next(c.value for c in actor.jar if c.name == "r27csrf")
        headers = {"X-CSRFToken": csrf, "Content-Type": mime, "X-Art-Slot": slot,
                   "X-Art-Source": SOURCE, "X-Art-License": LICENSE, "X-Art-Name": name}
        req = Request(actor.base + EDIT, data=body, headers={**headers, **extra})
        try:
            reply = actor.http.open(req, timeout=8)
        except HTTPError as error:
            reply = error
        with reply:
            self.assertEqual(reply.code, status)


class Artwork(UploadChecks, unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        root = cls.enterClassContext(tempfile.TemporaryDirectory())
        db = Path(root) / "art.sqlite3"
        os.environ["R27_DB"] = str(db)
        subprocess.run([sys.executable, "manage.py", "migrate", "--noinput", "-v0"], check=True)
        import accounts
        cls.addClassCleanup(accounts.django.db.connections.close_all)
        keys = [secrets.token_urlsafe(24) for _ in range(2)]
        accounts.create(*keys)
        cls.base = cls.enterClassContext(server(db))
        cls.editor = Browser(cls.base).login("editor", keys[0])
        cls.reader = Browser(cls.base).login("reader", keys[1])
        cls.editor.request("/admin/cms/series/add/", 302, name="المنارة", _save="save")

    def test_rejections(self):
        from cms.models import SeriesArt
        before = list(SeriesArt.objects.values_list("pk", "data"))
        png = sample("cover")
        self.reader.request(EDIT, 302)
        self.post(self.reader, "cover", png, 302)
        self.post(self.editor, "cover", png, 403, **{"X-CSRFToken": ""})
        for key, value in [("Content-Type", "image/jpeg"), ("X-Art-Name", "../cover.png"),
                           ("X-Art-Source", "https://example.invalid/"), ("X-Art-License", "")]:
            self.post(self.editor, "cover", png, 400, **{key: value})
        self.post(self.editor, "cover", b"x" * (1024 * 1024 + 1), 413)
        meta = PngImagePlugin.PngInfo()
        meta.add_text("private", "not-for-storage")
        altered = BytesIO()
        with Image.open(BytesIO(png)) as image:
            image.save(altered, "PNG", pnginfo=meta)
        wide = BytesIO()
        Image.new("RGB", (3841, 1)).save(wide, "PNG")
        for data in (png[:-1], b"<svg onload='x()'/>", wide.getvalue(), altered.getvalue()):
            self.post(self.editor, "cover", data, 400)
        self.assertEqual(list(SeriesArt.objects.values_list("pk", "data")), before)

    def test_publish_withdraw(self):
        from cms.models import SeriesArt
        self.assertIn(EDIT.encode(), self.editor.request("/admin/desk/"))
        self.assertIn(SOURCE.encode(), self.editor.request(EDIT))
        for slot in SAMPLES:
            self.post(self.editor, slot, sample(slot), 204)
            self.reader.request(READ + slot, 404)
            row = SeriesArt.objects.get(slot=slot)
            self.assertEqual((row.source, row.license_code), (SOURCE, LICENSE))
        form = dict(**PATTERN, series=1, season=1, number=1, title="الضوء", _save="save")
        self.editor.request("/admin/cms/episode/add/", 302, **form,
                            release_0="2099-01-01", release_1="18:00:00")
        for slot in SAMPLES:
            self.reader.request(READ + slot, 404)
        self.editor.request("/admin/cms/episode/1/change/", 302, **form,
                            release_0="2000-01-01", release_1="18:00:00")
        for slot, (_, mime, fmt, size) in SAMPLES.items():
            Browser(self.base).request(READ + slot, 403)
            self.editor.request(READ + slot, 403)
            with self.reader.http.open(self.base + READ + slot, timeout=5) as reply:
                self.assertEqual(reply.headers.get_content_type(), mime)
                self.assertIn("no-store", reply.headers["Cache-Control"])
                self.assertNotIn("Content-Disposition", reply.headers)
                with Image.open(BytesIO(reply.read())) as image:
                    image.load()
                    self.assertEqual((image.format, image.size), (fmt, size))
                    self.assertFalse(image.getexif())
                    self.assertFalse({"private", "comment", "icc_profile"} & image.info.keys())
        self.editor.request("/admin/cms/episode/1/change/", 302, **form,
                            release_0="", release_1="")
        for slot in SAMPLES:
            self.reader.request(READ + slot, 404)


if __name__ == "__main__":
    os.chdir(Path(__file__).parent)
    os.umask(0o077)
    for key in list(os.environ):
        if key.startswith(("DJANGO_", "R27_")):
            del os.environ[key]
    unittest.main()
