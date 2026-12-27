# SPDX-License-Identifier: GPL-3.0-only
"""Populated PostgreSQL 0003 -> 0004, editor upload and independent restore."""
import os
import secrets
import tempfile
import unittest
from copy import copy
from hashlib import sha256
from pathlib import Path

import psycopg
from datetime import datetime, timezone
from acceptance import PATTERN, Browser, EDIT, server
from art_acceptance import READ, UploadChecks
from cms.patterns import LICENSE, SAMPLES, SOURCE, sample
from postgres_acceptance import cluster, run


def snapshot(name, *, art=False):
    with psycopg.connect(host=os.environ["R27_PG_SOCKET"], dbname=name, user="r27_app",
                         port=5432, connect_timeout=4) as db:
        identity = db.execute("SELECT current_database(), current_user, inet_server_addr(), "
                              "current_setting('is_superuser')").fetchone()
        if identity != (name, "r27_app", None, "off") or db.info.server_version // 10000 != 17:
            raise RuntimeError("Unexpected database")
        queries = {
            "roles": "SELECT id, username, is_active, is_staff, is_superuser FROM auth_user ORDER BY id",
            "permissions": """SELECT u.user_id, c.app_label, c.model, p.codename
                FROM auth_user_user_permissions u JOIN auth_permission p ON p.id=u.permission_id
                JOIN django_content_type c ON c.id=p.content_type_id ORDER BY 1,2,3,4""",
            "series": "SELECT * FROM cms_series ORDER BY id",
            "episodes": "SELECT * FROM cms_episode ORDER BY id",
            "channels": "SELECT * FROM cms_livechannel ORDER BY id",
            "audit": "SELECT * FROM cms_audit ORDER BY id",
        }
        rows = {key: db.execute(query).fetchall() for key, query in queries.items()}
        if art:
            rows["art"] = [(sid, slot, source, license_code, sha256(data).hexdigest())
                           for sid, slot, source, license_code, data in db.execute(
                               "SELECT series_id, slot, source, license_code, data "
                               "FROM cms_seriesart ORDER BY slot")]
        return rows


class Upgrade(UploadChecks, unittest.TestCase):
    def test_upgrade_and_restore(self):
        socket = self.enterContext(tempfile.TemporaryDirectory(prefix="r27-pg-", dir="/tmp"))
        root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        os.environ.update(R27_DB="r27_test", R27_PG_SOCKET=socket, HOME=socket)
        self.enterContext(cluster(Path(socket), data_root=root))
        import accounts
        from django.core.management import call_command
        from django.db import connection
        from django.db.migrations.executor import MigrationExecutor
        self.addCleanup(connection.close)
        for target in [("auth",), ("admin",), ("sessions",), ("cms", "0003")]:
            call_command("migrate", *target, interactive=False, verbosity=0)
        applied = MigrationExecutor(connection).loader.applied_migrations
        self.assertIn(("cms", "0003_livechannel"), applied)
        self.assertNotIn("cms_seriesart", connection.introspection.table_names())
        keys = [secrets.token_urlsafe(24) for _ in range(2)]
        accounts.create(*keys)
        accounts.enable_channels()
        draft = dict(**PATTERN, series=1, season=1, number=1, title="المنارة", release_0="",
                     release_1="", _save="save")
        published = dict(draft, release_0="2000-01-01", release_1="12:00:00")
        with server("r27_test") as base:
            edit = Browser(base).login("editor", keys[0]).request
            edit("/admin/cms/series/add/", 302, name="سرّ البحر", _save="save")
        # Current forms require 0006. Seed the historical schema.
        old = MigrationExecutor(connection).loader.project_state([("cms", "0003_livechannel")]).apps
        actor = accounts.User.objects.get(username="editor")
        for n, title in enumerate(("المنارة", "الأفق"), 1):
            row = old.get_model("cms", "Episode").objects.create(
                series_id=1, season=1, number=n, title=title, announce=n == 2,
                release=datetime(2099, 1, 1, 12, tzinfo=timezone.utc) if n == 2 else None)
            old.get_model("cms", "Audit").objects.create(
                actor=actor.pk, target=row.pk, action="episode.create")
        for n, name in enumerate(("ليل", "نهار"), 1):
            row = old.get_model("cms", "LiveChannel").objects.create(
                name=name, position=n, group="سماء", published=n == 1)
            old.get_model("cms", "Audit").objects.create(
                actor=actor.pk, target=row.pk, action="livechannel.create")
        before = snapshot("r27_test")
        self.assertEqual([len(before[k]) for k in ("roles", "series", "episodes", "channels", "audit")],
                         [2, 1, 2, 2, 5])
        self.assertTrue(before["permissions"])
        call_command("migrate", "cms", "0004", interactive=False, verbosity=0)
        self.assertIn(("cms", "0004_seriesart"), MigrationExecutor(connection).loader.applied_migrations)
        self.assertEqual(before, snapshot("r27_test"))
        self.assertEqual(snapshot("r27_test", art=True)["art"], [])
        call_command("migrate", "cms", "0005", interactive=False, verbosity=0)
        previous = snapshot("r27_test")
        call_command("migrate", "cms", "0006", interactive=False, verbosity=0)
        upgraded = snapshot("r27_test")
        self.assertEqual([row[-3:] for row in upgraded["episodes"]], [(None, "", None)] * 2)
        upgraded["episodes"] = [row[:-3] for row in upgraded["episodes"]]
        self.assertEqual(previous, upgraded)
        connection.close()

        with server("r27_test") as base:
            editor = Browser(base).login("editor", keys[0])
            reader = Browser(base).login("reader", keys[1])
            self.assertEqual(reader.read("/schedule.json")["slots"], [])
            editor.request("/admin/cms/episode/2/change/", 302, **dict(draft, number=2,
                           title="الأفق", release_0="2099-01-01", release_1="12:00:00", announce="on"))
            self.assertEqual(len(reader.read("/schedule.json")["slots"]), 1)
            self.assertEqual(reader.read("/live/v1/channels.json")["channels"], [])
            editor.request("/admin/cms/livechannel/1/change/", 302, name="ليل", position=1,
                           group="سماء", published="on", _save="save", **PATTERN)
            self.assertEqual([c["name"] for c in reader.read("/live/v1/channels.json")["channels"]], ["ليل"])
            self.post(reader, "cover", sample("cover"), 302)
            self.post(editor, "cover", b"<svg/>", 400)
            self.assertEqual(snapshot("r27_test", art=True)["art"], [])
            for slot in SAMPLES:
                self.post(editor, slot, sample(slot), 204)
                reader.request(READ + slot, 404)
            editor.request(EDIT, 302, **published)
            digests = self.images(reader)
            editor.request(EDIT, 302, **draft)
            for slot in SAMPLES:
                reader.request(READ + slot, 404)
            editor.request(EDIT, 302, **published)
            self.assertEqual(self.images(reader), digests)

        saved = snapshot("r27_test", art=True)
        self.assertEqual(saved["art"], [(1, slot, SOURCE, LICENSE, digests[slot])
                                        for slot in sorted(SAMPLES)])
        options = ("-h", socket, "-p", "5432", "-U", "r27_app", "-w")
        dump = root / "art.dump"
        run("pg_dump", *options, "-Fc", "-f", dump, "r27_test")
        run("pg_restore", *options, "--single-transaction", "--exit-on-error", "-d", "r27_restore", dump)
        self.assertEqual(saved, snapshot("r27_restore", art=True))
        with server("r27_restore") as base:
            stale = Browser(base)
            for cookie in reader.jar:
                stale.jar.set_cookie(copy(cookie))
            editor = Browser(base).login("editor", keys[0])
            for denied in (Browser(base), stale, editor):
                for slot in SAMPLES:
                    denied.request(READ + slot, 403)
            fresh = Browser(base).login("reader", keys[1])
            self.assertEqual(self.images(fresh), digests)
            self.post(fresh, "cover", sample("cover"), 302)
            editor.request(EDIT, 302, **draft)
            for slot in SAMPLES:
                fresh.request(READ + slot, 404)
        self.assertEqual(saved, snapshot("r27_test", art=True))
        for name, value in digests.items():
            print(name, value)

    def images(self, reader):
        result = {}
        for slot in SAMPLES:
            body = reader.request(READ + slot)
            self.assertTrue(body)
            result[slot] = sha256(body).hexdigest()
        return result


if __name__ == "__main__":
    os.chdir(Path(__file__).parent)
    os.umask(0o077)
    for key in list(os.environ):
        if key.startswith(("PG", "DJANGO_", "R27_")):
            del os.environ[key]
    unittest.main()
