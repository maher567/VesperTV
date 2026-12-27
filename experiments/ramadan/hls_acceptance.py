# SPDX-License-Identifier: GPL-3.0-only
"""Disposable SQLite, real local admin, reader HTTP and offline decode."""
import os
import secrets
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import Request

from acceptance import PATTERN, Browser, server

ROOT = "/live/v1/r27-c1/hls/"
ASSETS = ("index.m3u8", "0.ts", "1.ts")


class ChannelHLS(unittest.TestCase):
    def blocked(self, browser, code):
        for name in ASSETS:
            body = browser.request(ROOT + name, code)
            self.assertIn(body, (b"", b'{"error": 403}'))

    def test_reader(self):
        directory = self.enterContext(tempfile.TemporaryDirectory())
        db = Path(directory) / "test.sqlite3"
        os.environ["R27_DB"] = str(db)
        subprocess.run([sys.executable, "manage.py", "migrate", "--noinput", "-v0"], check=True)
        import accounts
        from django.contrib.auth.models import Permission, User
        self.addCleanup(accounts.django.db.connections.close_all)
        passwords = [secrets.token_urlsafe(24) for _ in range(2)]
        accounts.create(*passwords)
        accounts.enable_channels()
        os.environ.update(R27_VIDEO="1", R27_HLS="1")
        base = self.enterContext(server(db))
        editor = Browser(base).login("editor", passwords[0])
        reader = Browser(base).login("reader", passwords[1])
        draft = dict(**PATTERN, name="قمر", group="تجربة", position=1, _save="save")
        edit = "/admin/cms/livechannel/1/change/"
        editor.request("/admin/cms/livechannel/add/", 302, **draft)
        self.blocked(reader, 404)
        editor.request(edit, 302, published="on", **draft)
        row, = reader.read("/live/v1/channels.json")["channels"]
        self.assertEqual(ROOT, f"/live/v1/{row['id']}/hls/")
        self.assertEqual(reader.read("/live/v1/r27-c1/source.json")["kind"], "synthetic-mp4")
        self.blocked(editor, 403)
        self.blocked(Browser(base), 403)
        for path in ("2.ts", "index.m3u8?x=1", "0.ts/extra", "../0.ts", "file.mp4"):
            reader.request(ROOT + path, 404)
        reader.request(ROOT.replace("c1/", "c99/") + "0.ts", 404)
        for name in ASSETS:
            url = base + ROOT + name
            reader.request(ROOT + name, 403, test="post")
            with self.assertRaises(HTTPError) as caught:
                reader.http.open(Request(url, headers={"Host": "127.0.0.1:1"}), timeout=5)
            with caught.exception as error:
                self.assertEqual(error.code, 400)
            for method in ("GET", "HEAD"):
                with reader.http.open(Request(url, method=method), timeout=5) as reply:
                    self.assertEqual(reply.code, 200)
                    self.assertIsNone(reply.headers.get("Location"))
                    self.assertIn("no-store", reply.headers["Cache-Control"])
                    mime = "video/mp2t" if name.endswith(".ts") else "application/vnd.apple.mpegurl"
                    self.assertEqual(reply.headers.get_content_type(), mime)
                    if method == "GET":
                        body = reply.read()
                        (Path(directory) / name).write_bytes(body)
                    else:
                        self.assertEqual(reply.read(), b"")
                    self.assertEqual(int(reply.headers["Content-Length"]), len(body))
        playlist = (Path(directory) / ASSETS[0]).read_text("ascii")
        self.assertEqual([s for s in playlist.splitlines() if not s.startswith("#")], list(ASSETS[1:]))
        self.assertNotIn("URI", playlist)
        self.assertNotIn("://", playlist)
        decoded = subprocess.check_output([
            "ffmpeg", "-nostdin", "-v", "error", "-xerror", "-protocol_whitelist", "file",
            "-i", "index.m3u8", "-map", "0:v:0", "-f", "framecrc", "-",
        ], cwd=directory, timeout=15)
        self.assertEqual(sum(line.startswith(b"0,") for line in decoded.splitlines()), 96)
        editor.request(edit, 302, **draft)
        self.blocked(reader, 404)
        editor.request(edit, 302, published="on", **draft)
        reader.request(ROOT + "0.ts")
        reader.request("/logout/", 302, test="logout")
        self.blocked(reader, 403)
        reader.login("reader", passwords[1])
        reader.request(ROOT + "1.ts")
        viewer = User.objects.get(username="reader")
        permission = Permission.objects.get(content_type__app_label="cms", codename="watch_channels")
        viewer.user_permissions.remove(permission)
        self.blocked(reader, 403)
        viewer.user_permissions.add(permission)
        del os.environ["R27_HLS"]
        with server(db) as disabled:
            mp4_only = Browser(disabled).login("reader", passwords[1])
            mp4_only.request("/live/v1/r27-c1/source.json")
            self.blocked(mp4_only, 404)


if __name__ == "__main__":
    os.chdir(Path(__file__).parent)
    os.umask(0o077)
    for key in list(os.environ):
        if key.startswith(("DJANGO_", "R27_")):
            del os.environ[key]
    unittest.main()
