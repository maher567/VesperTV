# SPDX-License-Identifier: GPL-3.0-only
"""Black-box loopback exercise with an isolated, disposable database."""
import json
import os
import secrets
import sqlite3
import subprocess
import sys
import tempfile
from contextlib import contextmanager
from datetime import datetime, timezone, timedelta
from unittest.mock import patch
from http.cookiejar import CookieJar
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import build_opener, HTTPCookieProcessor, HTTPRedirectHandler, ProxyHandler
from unittest import TestCase, main

CAT = "/catalog/series/ramadan.json"
META = "/meta/series/r27-s1.json"
STREAM = "/stream/series/r27-e1.json"
FILE = "/media/r27-e1.wav"
EDIT = "/admin/cms/episode/1/change/"


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


# Explicit attestation only for this project's generated test patterns.
PATTERN = dict(provenance="r27-testsrc-v1", starts_0="2000-01-01", starts_1="00:00:00",
               ends_0="2100-01-01", ends_1="00:00:00")


class Browser:
    def __init__(self, base):
        self.base = base
        self.jar = CookieJar()
        self.http = build_opener(ProxyHandler({}), HTTPCookieProcessor(self.jar), NoRedirect())

    def request(self, path, expected=200, **form):
        data = None
        if form:
            form["csrfmiddlewaretoken"] = next(c.value for c in self.jar if c.name == "r27csrf")
            data = urlencode(form).encode()
        try:
            reply = self.http.open(self.base + path, data, timeout=5)
        except HTTPError as error:
            reply = error
        with reply:
            if reply.code != expected:
                raise AssertionError(f"{path.split('?')[0]}: {reply.code} != {expected}")
            return reply.read()

    def login(self, name, password):
        path = "/admin/login/" if name == "editor" else "/login/"
        self.request(path)
        self.request(path, 302, username=name, password=password)
        return self

    def read(self, path):
        return json.loads(self.request(path))


@contextmanager
def server(db, port=0):
    process = subprocess.Popen([sys.executable, "manage.py", "serve"], stdout=subprocess.PIPE,
                               env=dict(os.environ, R27_DB=str(db), R27_PORT=str(port)))
    try:
        yield f"http://127.0.0.1:{int(process.stdout.readline())}"
    finally:
        process.terminate()
        process.wait(timeout=5)
        process.stdout.close()


class CMS(TestCase):
    def test_editor_reader_and_restore(self):
        with tempfile.TemporaryDirectory() as tmp:
            db = Path(tmp) / "test.sqlite3"
            os.environ["R27_DB"] = str(db)
            subprocess.run([sys.executable, "manage.py", "migrate", "--noinput", "-v0"], check=True)
            import accounts
            passwords = [secrets.token_urlsafe(24) for _ in range(2)]
            accounts.create(*passwords)
            accounts.django.db.connections.close_all()
            form = dict(**PATTERN, series=1, season=1, number=1, title="المفتاح",
                        release_0="", release_1="", _save="save")
            with server(db) as base:
                editor = Browser(base).login("editor", passwords[0])
                reader = Browser(base).login("reader", passwords[1])
                editor.request("/admin/cms/series/add/", 302, name="سر الميناء", _save="save")
                editor.request("/admin/cms/episode/add/", 302, **form)
                self.hidden(reader)
                form.update(release_0="2099-01-01", release_1="18:00:00")
                editor.request(EDIT, 302, **form)
                self.hidden(reader)
                reader.request(EDIT, 302, **dict(form, release_0="2000-01-01"))
                self.hidden(reader)
            from django.test import Client
            from django.contrib.auth.models import User
            viewer = Client(HTTP_HOST="127.0.0.1")
            viewer.force_login(User.objects.get(username="reader"))
            instant = datetime(2099, 1, 1, 18, tzinfo=timezone.utc)
            with patch("cms.models.now", return_value=instant - timedelta(microseconds=1)):
                self.assertEqual(viewer.get(META).status_code, 404)
            with patch("cms.models.now", return_value=instant):
                self.assertEqual(viewer.get(META).json()["meta"]["videos"][0]["title"], "المفتاح")
                self.assertEqual(viewer.get(FILE).status_code, 200)
            accounts.django.db.connections.close_all()
            with server(db) as base:
                editor = Browser(base).login("editor", passwords[0])
                reader = Browser(base).login("reader", passwords[1])
                self.assertIn(b"2099-01-01", editor.request(EDIT))
                self.hidden(reader)
                editor.request(EDIT, 302, **dict(form, release_0="2000-01-01"))
                self.visible(reader)
                for user in (Browser(base), editor):
                    for path in (CAT, META, STREAM, FILE):
                        user.request(path, 403)
                reader.request(EDIT, 302, **dict(form, title="forbidden"))
                self.visible(reader)
                self.assertIn(b"RIFF", reader.request(FILE))
            backup = Path(tmp) / "backup.sqlite3"
            restored = Path(tmp) / "restored.sqlite3"
            for source, dest in [(db, backup), (backup, restored)]:
                with sqlite3.connect(source) as src, sqlite3.connect(dest) as dst:
                    src.backup(dst)
                    self.assertEqual(dst.execute("pragma integrity_check").fetchone(), ("ok",))
                src.close()
                dst.close()
            with server(restored) as base:
                reader = Browser(base).login("reader", passwords[1])
                self.visible(reader)
                editor = Browser(base).login("editor", passwords[0])
                editor.request(EDIT, 302, **dict(form, release_0="", release_1=""))
                self.hidden(reader)
                Browser(base).request(CAT + "?marker=private-canary", 403)
            with sqlite3.connect(restored) as con:
                rows = con.execute("select * from cms_audit").fetchall()
                logs = str(rows) + str(con.execute("select * from django_admin_log").fetchall())
                for action in ("series.create", "episode.create", "episode.schedule",
                               "episode.publish", "episode.withdraw", "denied.media"):
                    self.assertIn(action, logs)
                for value in passwords + ["private-canary", "المفتاح", "سر الميناء"]:
                    self.assertNotIn(value, logs)
            con.close()

    def hidden(self, reader):
        self.assertEqual(reader.read(CAT), {"metas": []})
        for path in (META, STREAM, FILE):
            reader.request(path, 404)

    def visible(self, reader):
        paths = ["/manifest.json", CAT, META, STREAM]
        bodies = {p: reader.read(p) for p in paths}
        self.assertEqual(bodies[paths[0]]["catalogs"][0]["id"], "ramadan")
        self.assertEqual(bodies[CAT]["metas"][0]["name"], "سر الميناء")
        video = bodies[META]["meta"]["videos"][0]
        self.assertEqual((video["season"], video["episode"], video["title"]), (1, 1, "المفتاح"))
        self.assertEqual(bodies[STREAM]["streams"][0]["url"], reader.base + FILE)
        if os.getenv("R27_SAMPLE"):
            Path(os.environ["R27_SAMPLE"]).write_text(json.dumps(bodies))


if __name__ == "__main__":
    main()
