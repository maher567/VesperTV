# SPDX-License-Identifier: GPL-3.0-only
"""Drive a real local WSGI server with an in-process test clock."""
import os
import secrets
import subprocess
import sys
import tempfile
import unittest
from datetime import datetime, timedelta, timezone
from hashlib import sha256
from pathlib import Path
from threading import Thread
from time import perf_counter
from unittest.mock import patch
from urllib.request import Request

from acceptance import PATTERN, Browser

ROOT = "/live/v1/r27-c1/window/"
INDEX = ROOT + "index.m3u8"
EDIT = "/admin/cms/livechannel/1/change/"


class Window(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        directory = cls.enterClassContext(tempfile.TemporaryDirectory())
        os.environ["R27_DB"] = str(Path(directory) / "window.sqlite3")
        subprocess.run([sys.executable, "manage.py", "migrate", "cms", "0004", "-v0"], check=True)
        import sqlite3
        from contextlib import closing
        with closing(sqlite3.connect(os.environ["R27_DB"])) as db:
            db.execute('INSERT INTO cms_livechannel (name,"group",position,published) VALUES (?,?,1,1)',
                       ("قديم", "تجربة"))
            db.commit()
        subprocess.run([sys.executable, "manage.py", "migrate", "--noinput", "-v0"], check=True)
        import accounts
        from django.core.wsgi import get_wsgi_application
        from manage import Quiet, make_server
        cls.addClassCleanup(accounts.django.db.connections.close_all)
        cls.keys = [secrets.token_urlsafe(24) for _ in range(2)]
        accounts.create(*cls.keys)
        accounts.enable_channels()
        os.environ.update(R27_VIDEO="1", R27_HLS="1", R27_WINDOW="1")
        from cms import hls
        cls.hls = hls
        cls.clock = cls.enterClassContext(patch("cms.hls.monotonic", return_value=hls.START))
        server = cls.enterClassContext(make_server("127.0.0.1", 0, get_wsgi_application(),
                                                   handler_class=Quiet))
        worker = Thread(target=server.serve_forever)
        worker.start()
        cls.addClassCleanup(worker.join)
        cls.addClassCleanup(server.shutdown)
        cls.base = f"http://127.0.0.1:{server.server_port}"
        cls.editor = Browser(cls.base).login("editor", cls.keys[0])
        cls.form = dict(**PATTERN, name="موج", group="تجربة", position=1, _save="save")
        from cms.models import LiveChannel
        legacy = LiveChannel.objects.get(pk=1)
        if not legacy.published or legacy.name != "قديم" or legacy.provenance or legacy.starts or legacy.ends:
            raise AssertionError("Migration changed legacy publication or inferred rights")
        reader = Browser(cls.base).login("reader", cls.keys[1])
        reader.request(INDEX, 404)
        if reader.read("/live/v1/channels.json")["channels"]:
            raise AssertionError("Legacy channel exposed")
        if "المنشأ غير موثّق".encode() not in cls.editor.request("/admin/desk/"):
            raise AssertionError("Missing editorial explanation")

    def setUp(self):
        self.clock.return_value = self.hls.START
        self.reader = Browser(self.base).login("reader", self.keys[1])
        self.editor.request(EDIT, 302, **self.form, published="on")

    def test_rights(self):
        public = dict(self.form, published="on", starts_0="2027-02-09", ends_0="2027-02-10")
        for invalid in (dict(provenance=""), dict(provenance="https://example.invalid/"),
                        dict(ends_0=""), dict(ends_0="2027-02-09")):
            self.assertIn(b"errorlist", self.editor.request(EDIT, **dict(public, **invalid)))
        self.editor.request(EDIT, 302, **public)
        self.reader.request(EDIT, 302, **self.form)
        start = datetime(2027, 2, 9, tzinfo=timezone.utc)
        end = start + timedelta(days=1)
        tick = timedelta(microseconds=1)
        paths = ("source.json", "hls/index.m3u8", "hls/0.ts", "window/index.m3u8", "window/0.ts")
        with patch("cms.models.now") as clock:
            for instant, reason in [(start - tick, "لم تبدأ الإتاحة"), (start, ""),
                                    (end - tick, ""), (end, "انتهت الإتاحة"),
                                    (end + tick, "انتهت الإتاحة")]:
                with self.subTest(instant=instant):
                    clock.return_value = instant
                    rows = self.reader.read("/live/v1/channels.json")["channels"]
                    self.assertEqual(len(rows), 0 if reason else 1)
                    if reason:
                        self.assertIn(reason.encode(), self.editor.request("/admin/desk/"))
                    for suffix in [".mp4", *("/" + path for path in paths)]:
                        body = self.reader.request("/live/v1/r27-c1" + suffix, 404 if reason else 200)
                        self.assertEqual(bool(body), not reason)

    def test_access(self):
        from django.contrib.auth.models import Permission, User
        def denied(actor, status):
            for path in (INDEX, ROOT + "0.ts"):
                actor.request(path, status)

        denied(Browser(self.base), 403)
        denied(self.editor, 403)
        self.reader.request(ROOT + "0.ts")
        self.editor.request(EDIT, 302, **self.form)
        denied(self.reader, 404)
        self.editor.request(EDIT, 302, **self.form, published="on")
        viewer = User.objects.get(username="reader")
        permission = Permission.objects.get(content_type__app_label="cms", codename="watch_channels")
        viewer.user_permissions.remove(permission)
        try:
            denied(self.reader, 403)
        finally:
            viewer.user_permissions.add(permission)
        self.reader.request(INDEX)
        self.reader.request("/logout/", 302, test="logout")
        denied(self.reader, 403)

    def test_window(self):
        get = self.reader.request
        with patch.dict(os.environ, R27_WINDOW="0"):
            get(INDEX, 404)
            get(ROOT + "0.ts", 404)
            self.assertIn(b"#EXT-X-ENDLIST", get("/live/v1/r27-c1/hls/index.m3u8"))
        for path in ("00.ts", "0.ts?x=1", "x.ts", "3.ts", "12345678901.ts", "0.ts/extra"):
            get(ROOT + path, 404)
        get(INDEX, 403, test="method")
        with self.reader.http.open(Request(self.base + INDEX, method="HEAD"), timeout=3) as reply:
            self.assertIn("no-store", reply.headers["Cache-Control"])
            self.assertEqual(reply.headers.get_content_type(), "application/vnd.apple.mpegurl")
            self.assertEqual(reply.read(), b"")
        self.hls.segment.cache_clear()
        digests = []
        sample = []
        for first in range(10):
            self.clock.return_value = self.hls.START + 2 * first
            manifest = get(INDEX)
            lines = manifest.decode("ascii").splitlines()
            self.assertIn(f"#EXT-X-MEDIA-SEQUENCE:{first}", lines)
            self.assertIn(f"#EXT-X-DISCONTINUITY-SEQUENCE:{first}", lines)
            self.assertNotIn(b"ENDLIST", manifest)
            self.assertNotIn(b"PLAYLIST-TYPE", manifest)
            self.assertEqual([s for s in lines if not s.startswith("#")],
                             [f"{n}.ts" for n in range(first, first + 3)])
            self.clock.return_value += 1.999
            self.assertEqual(get(INDEX), manifest)
            body = get(ROOT + f"{first}.ts")
            if first < 3:
                sample.append(body)
            digests.append(sha256(body).digest())
            self.assertLessEqual(len(body), 256 * 1024)
            self.assertLessEqual(self.hls.segment.cache_info().currsize, 7)
        self.assertEqual(len(set(digests)), 10)
        self.assertEqual(sha256(get(ROOT + "5.ts")).digest(), digests[5])
        get(ROOT + "4.ts", 404)
        misses = self.hls.segment.cache_info().misses
        get(ROOT + "12.ts", 404)
        self.assertEqual(self.hls.segment.cache_info().misses, misses)
        # Simulate a stalled encoder, then retry the same uncached sequence.
        with patch("cms.hls.subprocess.check_output", side_effect=subprocess.TimeoutExpired("ffmpeg", 5)):
            get(ROOT + "11.ts", 503)
        get(ROOT + "11.ts")
        start = perf_counter()
        for data in sample:
            decoded = subprocess.check_output([
                "ffmpeg", "-nostdin", "-v", "error", "-xerror", "-protocol_whitelist", "pipe",
                "-f", "mpegts", "-i", "pipe:0", "-map", "0:v:0", "-f", "framecrc", "-",
            ], input=data, timeout=10)
            self.assertEqual(sum(line.startswith(b"0,") for line in decoded.splitlines()), 48)
        print(f"144 frames, {sum(map(len, sample))} bytes, {perf_counter()-start:.3f}s including process starts")


if __name__ == "__main__":
    os.chdir(Path(__file__).parent)
    os.umask(0o077)
    for key in list(os.environ):
        if key.startswith(("DJANGO_", "R27_")):
            del os.environ[key]
    unittest.main()
