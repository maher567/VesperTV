# SPDX-License-Identifier: GPL-3.0-only
"""Replay the exact media path after access changes, using real Django HTTP."""
import copy
import json
import os
import secrets
import subprocess
import sys
import tempfile
from datetime import timedelta
from pathlib import Path
from unittest import TestCase, main
from acceptance import Browser, EDIT, STREAM, server

MEDIA = "/media/r27-e1.mp4"


class MediaAccess(TestCase):
    def test_session_and_publication(self):
        with tempfile.TemporaryDirectory() as tmp:
            db = Path(tmp) / "video.sqlite3"
            os.environ.update(R27_DB=str(db), R27_VIDEO="1")
            subprocess.run([sys.executable, "manage.py", "migrate", "--noinput", "-v0"], check=True)
            import accounts
            from django.contrib.auth.models import Permission, User
            from django.contrib.sessions.models import Session
            from django.utils import timezone
            edit, read = secrets.token_urlsafe(24), secrets.token_urlsafe(24)
            accounts.create(edit, read)
            user = User.objects.get(username="reader")
            watch = Permission.objects.get(content_type__app_label="cms", codename="watch")
            with server(db) as base:
                editor = Browser(base).login("editor", edit)
                reader = Browser(base).login("reader", read)
                editor.request("/admin/cms/series/add/", 302, name="سر الميناء", _save="save")
                draft = dict(series=1, season=1, number=1, title="المفتاح",
                             release_0="", release_1="", _save="save")
                published = dict(draft, release_0="2000-01-01", release_1="00:00:00")
                editor.request("/admin/cms/episode/add/", 302, **draft)
                self.denied(reader, 404)
                editor.request(EDIT, 302, **published)
                self.denied(editor)
                self.denied(Browser(base))
                self.assertEqual(reader.read(STREAM)["streams"][0]["url"], base+MEDIA)
                data = reader.request(MEDIA)
                info = subprocess.check_output([
                    "ffprobe", "-v", "error", "-show_streams", "-of", "json", "pipe:0"
                ], input=data, timeout=10)
                video, = json.loads(info)["streams"]
                self.assertEqual((video["codec_name"], video["width"], video["height"]),
                                 ("h264", 320, 180))
                self.assertAlmostEqual(float(video["duration"]), 4.0, places=1)
                editor.request(EDIT, 302, **draft)
                self.denied(reader, 404)
                editor.request(EDIT, 302, **published)
                user.user_permissions.remove(watch)
                self.denied(reader)
                user.user_permissions.add(watch)
                self.assertEqual(reader.request(MEDIA), data)
                replay = Browser(base)
                for cookie in reader.jar:
                    replay.jar.set_cookie(copy.copy(cookie))
                reader.request("/logout/", 302, confirm="yes")
                self.denied(replay)
                fresh = Browser(base).login("reader", read)
                self.assertEqual(fresh.request(MEDIA), data)
                key = next(c.value for c in fresh.jar if c.name == "r27session")
                Session.objects.filter(session_key=key).update(
                    expire_date=timezone.now()-timedelta(seconds=1))
                self.denied(fresh)

    def denied(self, browser, code=403):
        for path in (STREAM, MEDIA):
            self.assertEqual(json.loads(browser.request(path, code)), {"error": code})


if __name__ == "__main__":
    main()
