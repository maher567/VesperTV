# SPDX-License-Identifier: GPL-3.0-only
"""Private loopback CMS with a fixed publication clock and synthetic MP4."""
import os
import secrets
import subprocess
import sys
import tempfile
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path

from acceptance import Browser, CAT, EDIT, META, PATTERN, STREAM
from art_acceptance import READ, UploadChecks
from cms.patterns import SAMPLES, sample
from reader_scenario import timed_server


class EpisodeWindow(UploadChecks, unittest.TestCase):
    def test_editor_to_reader(self):
        root = self.enterContext(tempfile.TemporaryDirectory())
        os.environ.update(R27_DB=str(Path(root) / "episodes.sqlite3"), R27_VIDEO="1")
        subprocess.run([sys.executable, "manage.py", "migrate", "--noinput", "-v0"], check=True)
        import accounts
        self.addCleanup(accounts.django.db.connections.close_all)
        keys = [secrets.token_urlsafe(24) for _ in range(2)]
        accounts.create(*keys)
        start = datetime(2027, 2, 9, tzinfo=timezone.utc)
        end = start + timedelta(days=1)
        tick = timedelta(microseconds=1)
        clock = [start - tick]
        base = self.enterContext(timed_server(clock))
        editor = Browser(base).login("editor", keys[0])
        reader = Browser(base).login("reader", keys[1])
        editor.request("/admin/cms/series/add/", 302, name="ليل", _save="save")
        for slot in SAMPLES:
            self.post(editor, slot, sample(slot), 204)
        form = dict(PATTERN, series=1, season=1, number=1, title="النجمة", _save="save",
                    release_0="2027-02-08", release_1="23:00:00",
                    starts_0="2027-02-09", ends_0="2027-02-10")
        add = "/admin/cms/episode/add/"
        for invalid in (dict(provenance=""), dict(ends_0=""), dict(release_0="2027-02-11")):
            self.assertIn(b"errorlist", editor.request(add, **dict(form, **invalid)))
        editor.request(add, 302, **form)
        schedule = "/schedule.json"
        self.assertEqual(reader.read(schedule)["slots"], [])
        reader.request(EDIT, 302, **form, announce="on")
        self.assertEqual(reader.read(schedule)["slots"], [])
        editor.request(EDIT, 302, **form, announce="on")
        paths = [META, STREAM, "/media/r27-e1.mp4", *(READ + s for s in SAMPLES)]
        for denied in (editor, Browser(base)):
            for path in [CAT, schedule, *paths]:
                denied.request(path, 403)

        def hidden():
            self.assertEqual(reader.read(CAT)["metas"], [])
            for path in paths:
                reader.request(path, 404)

        slot = dict(series="عرض قادم", season=1, episode=1, utc=start.isoformat(), available=False)
        self.assertEqual(reader.read(schedule)["slots"], [slot])
        hidden()
        for clock[0] in (start, end - tick):
            self.assertEqual(reader.read(schedule)["slots"], [dict(slot, series="ليل", available=True)])
            self.assertEqual(reader.read(CAT)["metas"][0]["name"], "ليل")
            video, = reader.read(META)["meta"]["videos"]
            self.assertEqual((video["title"], video["released"]), ("النجمة", start.isoformat()))
            for path in paths[1:]:
                self.assertTrue(reader.request(path))
        for clock[0] in (end, end + tick):
            self.assertEqual(reader.read(schedule)["slots"], [])
            hidden()
            self.assertIn("انتهت الإتاحة".encode(), editor.request("/admin/desk/"))
        clock[0] = start
        editor.request(EDIT, 302, **dict(form, release_0="", release_1=""))
        self.assertEqual(reader.read(schedule)["slots"], [])
        hidden()


if __name__ == "__main__":
    os.chdir(Path(__file__).parent)
    os.umask(0o077)
    for key in list(os.environ):
        if key.startswith(("PG", "DJANGO_", "R27_")):
            del os.environ[key]
    unittest.main()
