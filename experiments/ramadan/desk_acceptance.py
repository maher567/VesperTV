# SPDX-License-Identifier: GPL-3.0-only
"""Real loopback admin forms and permission checks on disposable SQLite."""
import os
import secrets
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from acceptance import PATTERN, Browser, server

DESK = "/admin/desk/"


class Desk(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        tmp = cls.enterClassContext(tempfile.TemporaryDirectory())
        db = Path(tmp) / "desk.sqlite3"
        os.environ["R27_DB"] = str(db)
        subprocess.run([sys.executable, "manage.py", "migrate", "--noinput", "-v0"], check=True)
        import accounts
        cls.addClassCleanup(accounts.django.db.connections.close_all)
        keys = [secrets.token_urlsafe(24) for _ in range(2)]
        accounts.create(*keys)
        cls.base = cls.enterClassContext(server(db))
        cls.editor = Browser(cls.base).login("editor", keys[0])
        cls.reader = Browser(cls.base).login("reader", keys[1])

    def test_access(self):
        for visitor in (Browser(self.base), self.reader):
            for url in (DESK, DESK + "?state=draft", "/admin/", "/admin/cms/audit/"):
                self.assertEqual(visitor.request(url, 302), b"")

    def test_publication(self):
        import accounts
        get = self.editor.request
        self.assertIn(b'href="/admin/desk/"', get("/admin/"))
        self.assertNotIn("القنوات", get(DESK).decode())
        accounts.enable_channels()
        for name in ("سرّ الميناء", "ليالي السرو"):
            get("/admin/cms/series/add/", 302, name=name, _save="save")
        form = dict(**PATTERN, series=1, season=1, number=1, title="رسالة عند الفجر",
                    release_0="", release_1="", _save="save")
        get("/admin/cms/episode/add/", 302, **form)
        self.assertIn("مسودة · 1", get(DESK).decode())
        edit = "/admin/cms/episode/1/change/"
        form.update(release_0="2000-02-01", release_1="18:00:00")
        get(edit, 302, **form)
        for number, title, day in [(2, "الصندوق الأزرق", "2099-02-15"), (3, "قارب الغياب", "")]:
            get("/admin/cms/episode/add/", 302, **dict(form, number=number, title=title,
                release_0=day, release_1="19:00:00" if day else ""))
        station = dict(**PATTERN, name="أفق", group="طبيعة", position=1, _save="save")
        get("/admin/cms/livechannel/add/", 302, **station, published="on")
        get("/admin/cms/livechannel/add/", 302, **dict(station, name="شروق", position=2))
        page = get(DESK).decode()
        for value in ('lang="ar" dir="rtl"', 'name="viewport"', ':focus-visible', edit,
                      "منشور · 1", "مجدول · 1", "مسودة · 1", "حلقات متاحة · 1",
                      "قنوات منشورة · 1", "المسلسلات · 2", "/admin/cms/livechannel/1/change/"):
            self.assertIn(value, page)
        for key, title in (("draft", "قارب الغياب"), ("scheduled", "الصندوق الأزرق"),
                           ("published", form["title"])):
            filtered = get(DESK + "?state=" + key).decode()
            self.assertIn(title, filtered)
            self.assertEqual(filtered.count('href="/admin/cms/episode/'), 3)
        self.assertEqual(self.reader.request(DESK + "?state=draft", 302), b"")
        get(edit, 302, **dict(form, release_0="", release_1=""))
        get("/admin/cms/livechannel/1/change/", 302, **station)
        after = get(DESK).decode()
        for value in ("منشور · 0", "مسودة · 2", "قنوات منشورة · 0", "حلقات متاحة · 0"):
            self.assertIn(value, after)


if __name__ == "__main__":
    os.chdir(Path(__file__).parent)
    os.umask(0o077)
    for key in list(os.environ):
        if key.startswith(("DJANGO_", "R27_")):
            del os.environ[key]
    unittest.main()
