# SPDX-License-Identifier: GPL-3.0-only
"""Loopback editor to reader contract on an upgraded private PostgreSQL cluster."""
import os
import secrets
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from urllib.request import Request

from acceptance import PATTERN, Browser, CAT, META, server
from postgres_acceptance import cluster

INDEX = "/live/v1/channels.json"
SOURCE = "/live/v1/r27-c1/source.json"
FILE = "/live/v1/r27-c1.mp4"
ADD = "/admin/cms/livechannel/add/"
EDIT = "/admin/cms/livechannel/1/change/"


class Channels(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        root = cls.enterClassContext(tempfile.TemporaryDirectory(prefix="r27-pg-", dir="/tmp"))
        os.environ.update(R27_PG_SOCKET=root, R27_DB="r27_test", HOME=root)
        data = Path(cls.enterClassContext(tempfile.TemporaryDirectory()))
        cls.enterClassContext(cluster(Path(root), data_root=data))
        import accounts
        from django.apps import apps
        from django.db import connections
        from django.core.management import call_command
        from schedule_upgrade import snapshot, upgrade, verify_backend
        cls.addClassCleanup(connections.close_all)
        cls.passwords = [secrets.token_urlsafe(24) for _ in range(2)]
        upgrade(*cls.passwords)
        before = snapshot(apps)
        call_command("migrate", interactive=False, verbosity=0)
        connections.close_all()
        verify_backend()
        if before != snapshot(apps):
            raise RuntimeError("0003 changed existing rows or permissions")
        os.environ["R27_VIDEO"] = "1"
        cls.base = cls.enterClassContext(server("r27_test"))

    def test_editor_and_reader(self):
        from cms.models import Audit, LiveChannel
        from django.contrib.auth.models import User, Permission
        reader = Browser(self.base).login("reader", self.passwords[1])
        editor = Browser(self.base).login("editor", self.passwords[0])
        reader.request(INDEX, 403)
        editor.request(ADD, 403)
        subprocess.run([sys.executable, "-B", "accounts.py", "--channels"], check=True)
        self.assertEqual(reader.read(INDEX), {"channels": []})
        self.assertIn("اسم القناة".encode(), editor.request(ADD))
        draft = dict(**PATTERN, name="شروق", group="تجارب", position=20, _save="save")
        editor.request(ADD, 302, **draft)
        self.assertFalse(LiveChannel.objects.get(pk=1).published)
        reader.request(ADD, 302, **draft)
        reader.request(EDIT, 302, **draft, published="on")
        self.assertEqual(LiveChannel.objects.count(), 1)
        self.hidden(reader)
        for path in ("/live/v1/r27-c999/source.json", "/live/v1/r27-c999.mp4"):
            self.assertEqual(reader.request(path, 404), b"")
        editor.request(EDIT, 302, **draft, published="on", url="https://example.invalid/")
        editor.request(ADD, 302, **dict(draft, name="سحاب", position=10), published="on")
        editor.request(ADD, 302, **dict(draft, name="قمر", group="سماء"), published="on")
        self.assertEqual(reader.read(INDEX)["channels"], [
            dict(id="r27-c2", name="سحاب", group="تجارب", position=10),
            dict(id="r27-c1", name="شروق", group="تجارب", position=20),
            dict(id="r27-c3", name="قمر", group="سماء", position=20)])
        for user in (editor, Browser(self.base)):
            for path in (INDEX, SOURCE, FILE):
                user.request(path, 403)
        self.assertEqual(reader.read(SOURCE), {"kind": "synthetic-mp4", "path": FILE})
        with reader.http.open(Request(self.base + FILE, headers={"Range": "bytes=0-11"}),
                              timeout=5) as reply:
            self.assertEqual(reply.code, 206)
            self.assertIn("no-store", reply.headers["Cache-Control"])
            self.assertEqual(reply.read()[4:8], b"ftyp")
        editor.request(EDIT, 302, **draft)
        self.hidden(reader)
        self.assertEqual(len(reader.read(INDEX)["channels"]), 2)
        self.assertTrue(Audit.objects.filter(action="livechannel.withdraw", target=1).exists())
        self.assertTrue(Audit.objects.filter(action="livechannel.publish", target=1).exists())
        editor.request(EDIT, 302, **draft, published="on")
        reader.request(SOURCE)
        viewer = User.objects.get(username="reader")
        viewer.user_permissions.remove(Permission.objects.get(
            content_type__app_label="cms", codename="watch_channels"))
        for path in (INDEX, SOURCE, FILE):
            reader.request(path, 403)
        # Existing episode editing and reading remain independent.
        editor.request("/admin/cms/episode/1/change/", 302, **PATTERN, series=1, season=1, number=1,
                       title="المفتاح", release_0="2000-01-01", release_1="18:00:00", _save="save")
        self.assertEqual(reader.read(CAT)["metas"][0]["name"], "سر الميناء")
        self.assertEqual(reader.read(META)["meta"]["videos"][0]["title"], "المفتاح")

    def hidden(self, reader):
        self.assertNotIn("شروق".encode(), reader.request(INDEX))
        self.assertNotIn("r27-c1", [row["id"] for row in reader.read(INDEX)["channels"]])
        for path in (SOURCE, FILE):
            self.assertEqual(reader.request(path, 404), b"")


if __name__ == "__main__":
    os.chdir(Path(__file__).parent)
    os.umask(0o077)
    for key in list(os.environ):
        if key.startswith(("PG", "DJANGO_", "R27_")):
            del os.environ[key]
    unittest.main()
