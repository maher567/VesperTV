# SPDX-License-Identifier: GPL-3.0-only
"""Run standalone in the local Django environment."""
import os
import secrets
import subprocess
import sys
import tempfile
import unittest
from datetime import timedelta
from pathlib import Path
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.request import Request

from acceptance import PATTERN, Browser, CAT, EDIT, META, STREAM, server

MEDIA = "/media/r27-e1.mp4"


class Ranges(unittest.TestCase):
    def fetch(self, browser, status, value=None, method="GET", **headers):
        if value is not None:
            headers["Range"] = value
        req = Request(browser.base + MEDIA, headers=headers, method=method)
        try:
            reply = browser.http.open(req, timeout=5)
        except HTTPError as error:
            reply = error
        with reply:
            self.assertEqual(reply.code, status)
            data = reply.read()
            h = reply.headers
            self.assertIn("no-store", h["Cache-Control"])
            for key in ("Location", "Content-Disposition"):
                self.assertIsNone(h.get(key))
            if method == "HEAD":
                self.assertEqual(len(data), 0)
            if status in (403, 404):
                self.assertIsNone(h.get("Accept-Ranges"))
                self.assertIsNone(h.get("Content-Range"))
                self.assertNotEqual(h.get_content_type(), "video/mp4")
                self.assertIn(data, (b"", b'{"error": %d}' % status))
            else:
                self.assertEqual(h["Accept-Ranges"], "bytes")
                if status != 416:
                    self.assertEqual(h.get_content_type(), "video/mp4")
                if method == "GET":
                    self.assertEqual(int(h["Content-Length"]), len(data))
            return h, data

    def denied(self, browser, status=403):
        self.fetch(browser, status, "bytes=0-1")
        self.fetch(browser, status, "bytes=-0")
        self.fetch(browser, status, method="HEAD")

    def ranges(self, reader):
        h, full = self.fetch(reader, 200)
        size = len(full)
        print(f"synthetic MP4: {size} bytes")
        self.assertGreater(size, 1024**2)
        self.assertEqual(full[4:8], b"ftyp")
        self.assertIsNone(h.get("Content-Range"))
        head, _ = self.fetch(reader, 200, "bytes=0-1", "HEAD")
        self.assertEqual(int(head["Content-Length"]), size)
        for spec, start, end in [
            ("0-0", 0, 0), ("65535-145000", 65535, 145000),
            (f"{size-5}-", size-5, size-1), ("-19", size-19, size-1),
            (f"{size-1}-{size+1}", size-1, size-1), (f"-{size+1}", 0, size-1),
        ]:
            h, data = self.fetch(reader, 206, "bytes=" + spec)
            self.assertEqual(h["Content-Range"], f"bytes {start}-{end}/{size}")
            self.assertTrue(data == full[start:end+1])
        for spec in ("-", "-0", "2-1", "x-3", "0-1,4-5", f"{size}-", "9"*4500 + "-"):
            h, data = self.fetch(reader, 416, "bytes=" + spec)
            self.assertEqual(h["Content-Range"], f"bytes */{size}")
            self.assertFalse(data)
        self.assertTrue(self.fetch(reader, 200, "items=1-2")[1] == full)
        self.assertTrue(self.fetch(reader, 200, "bytes=1-2", **{"If-Range": '"old"'})[1] == full)

    def test_http(self):
        with tempfile.TemporaryDirectory() as tmp:
            db = Path(tmp) / "test.sqlite3"
            os.environ["R27_DB"] = str(db)
            subprocess.run([sys.executable, "manage.py", "migrate", "--noinput", "-v0"], check=True)
            import accounts
            from django.contrib.sessions.models import Session
            from django.utils.timezone import now
            passwords = [secrets.token_urlsafe(24) for _ in range(2)]
            accounts.create(*passwords)
            viewer = accounts.User.objects.get(username="reader")
            watch = viewer.user_permissions.get(codename="watch")
            form = dict(**PATTERN, series=1, season=1, number=1, title="المفتاح",
                        release_0="", release_1="", _save="save")
            published = dict(form, release_0="2000-01-01", release_1="18:00:00")
            with patch.dict(os.environ, R27_VIDEO="1", R27_LARGE_CLIP="1"), server(db) as base:
                editor = Browser(base).login("editor", passwords[0])
                reader = Browser(base).login("reader", passwords[1])
                editor.request("/admin/cms/series/add/", 302, name="سر الميناء", _save="save")
                editor.request("/admin/cms/episode/add/", 302, **form)
                self.denied(reader, 404)
                editor.request(EDIT, 302, **published)
                self.assertEqual(reader.read(CAT)["metas"][0]["name"], "سر الميناء")
                self.assertEqual(reader.read(META)["meta"]["videos"][0]["title"], "المفتاح")
                self.assertEqual(reader.read(STREAM)["streams"][0]["url"], base + MEDIA)
                self.denied(Browser(base))
                self.denied(editor)
                self.ranges(reader)
                editor.request(EDIT, 302, **form)
                reader.request(STREAM, 404)
                self.denied(reader, 404)
                editor.request(EDIT, 302, **published)
                viewer.user_permissions.remove(watch)
                self.denied(reader)
                viewer.user_permissions.add(watch)
                self.fetch(reader, 206, "bytes=0-1")
                replay = Browser(base)
                replay.jar.set_cookie(next(c for c in reader.jar if c.name == "r27session"))
                reader.request("/logout/", 302, action="logout")
                self.denied(replay)
                reader = Browser(base).login("reader", passwords[1])
                self.fetch(reader, 206, "bytes=0-1")
                key = next(c.value for c in reader.jar if c.name == "r27session")
                self.assertEqual(Session.objects.filter(session_key=key).update(
                    expire_date=now()-timedelta(seconds=1)), 1)
                self.denied(reader)
            with patch.dict(os.environ, R27_VIDEO="1"), server(db) as base:
                reader = Browser(base).login("reader", passwords[1])
                self.assertEqual(reader.read(STREAM)["streams"][0]["url"], base + MEDIA)
                _, small = self.fetch(reader, 200)
                self.assertEqual(small[4:8], b"ftyp")
                self.assertLessEqual(len(small), 1024**2)
                print(f"default MP4: {len(small)} bytes")
            accounts.django.db.connections.close_all()

    def test_read_bound(self):
        from cms.clip import chunks
        with tempfile.TemporaryFile() as f:
            f.truncate(2**21)
            with patch("cms.clip.os.pread", wraps=os.pread) as read:
                lengths = [len(b) for b in chunks(f.fileno(), 11, 2**20+3)]
                self.assertEqual(lengths, [65536]*16 + [3])
                self.assertEqual([c.args[1] for c in read.call_args_list], lengths)


if __name__ == "__main__":
    os.umask(0o077)
    for name in list(os.environ):
        if name.startswith(("R27_", "DJANGO_", "PG")):
            del os.environ[name]
    unittest.main()
