# SPDX-License-Identifier: GPL-3.0-only
"""Disposable PostgreSQL 17 acceptance test. Run as an unprivileged Linux user."""
import os
import pwd
import re
import secrets
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from pathlib import Path
from threading import Barrier
from unittest import TestCase, main
from unittest.mock import patch

import psycopg
import acceptance as http
from cms.local_postgres import database
from django.core.exceptions import ImproperlyConfigured


def run(*args):
    subprocess.run(args, check=True, stdout=subprocess.DEVNULL, timeout=45)


@contextmanager
def cluster(root, *, data_root=None):
    data = (data_root or root) / "data"
    user = pwd.getpwuid(os.getuid()).pw_name
    if not os.getuid() or not re.fullmatch(r"[A-Za-z0-9_-]+", user):
        raise RuntimeError("Run under a disposable unprivileged Linux user")
    run("initdb", "-D", data, "--locale=C", "-E", "UTF8",
        "--auth-local=peer", "--auth-host=reject")
    # Only the kernel-authenticated cluster owner may use the limited CMS role.
    with (data / "pg_ident.conf").open("a") as identities:
        identities.write(f"\nr27 {user} r27_app\n")
    hba = data / "pg_hba.conf"
    hba.write_text("local r27_test,r27_restore r27_app peer map=r27\n" + hba.read_text())
    with (data / "postgresql.conf").open("a") as conf:
        conf.write(f"\nlisten_addresses = ''\nunix_socket_directories = '{root}'\n"
                   "unix_socket_permissions = 0700\nshared_buffers = '16MB'\n"
                   "max_connections = 12\njit = off\nport = 5432\n")
    ctl = ("pg_ctl", "-D", data, "-w", "-t", "25")

    def start():
        run(*ctl, "-l", root / "postgres.log", "start")

    start()
    try:
        with psycopg.connect(host=str(root), dbname="postgres", user=user,
                             port=5432, autocommit=True) as admin:
            if admin.info.server_version // 10000 != 17:
                raise RuntimeError("PostgreSQL 17 required")
            if admin.execute("SHOW listen_addresses").fetchone()[0]:
                raise RuntimeError("Expected socket-only cluster")
            admin.execute("CREATE ROLE r27_app LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE")
            admin.execute("CREATE DATABASE r27_test OWNER r27_app")
            admin.execute("CREATE DATABASE r27_restore OWNER r27_app")
        yield ctl, start
    finally:
        if (data / "postmaster.pid").exists():
            run(*ctl, "-m", "fast", "stop")


class Postgres(TestCase):
    def test_reject_network_and_ambient_config(self):
        for path, extra in [("localhost", {}), ("/tmp/r27-pg-test", {"PGHOSTADDR": "127.0.0.1"})]:
            with patch.dict(os.environ, R27_PG_SOCKET=path, R27_DB="r27_test", **extra):
                self.assertRaises(ImproperlyConfigured, database)

    def test_private_directory_required(self):
        with tempfile.TemporaryDirectory(prefix="r27-pg-", dir="/tmp") as path:
            with patch.dict(os.environ, R27_PG_SOCKET=path, R27_DB="r27_test"):
                self.assertEqual(database()["HOST"], path)
                os.chmod(path, 0o750)
                self.assertRaises(ImproperlyConfigured, database)

    def test_local_cms(self):
        with tempfile.TemporaryDirectory(prefix="r27-pg-", dir="/tmp") as tmp:
            root = Path(tmp)
            os.environ.update(R27_PG_SOCKET=tmp, R27_DB="r27_test", HOME=tmp)
            with tempfile.TemporaryDirectory() as data, cluster(root, data_root=Path(data)) as (ctl, start):
                run(sys.executable, "manage.py", "migrate", "--noinput")
                import accounts
                from django.db import connection, connections
                self.assertEqual(connection.vendor, "postgresql")
                with connection.cursor() as cursor:
                    cursor.execute("SELECT current_user, inet_server_addr(), "
                                   "current_setting('is_superuser')")
                    self.assertEqual(cursor.fetchone(), ("r27_app", None, "off"))
                passwords = [secrets.token_urlsafe(24) for _ in range(2)]
                accounts.create(*passwords)
                self.editorial(passwords)
                self.race()
                connections.close_all()
                run(*ctl, "-m", "fast", "stop")
                start()
                with http.server("r27_test") as base:
                    http.CMS().visible(http.Browser(base).login("reader", passwords[1]))
                options = ("-h", tmp, "-p", "5432", "-U", "r27_app", "-w")
                backup = root / "backup.dump"
                run("pg_dump", *options, "-Fc", "-f", backup, "r27_test")
                run("pg_restore", *options, "--exit-on-error", "--single-transaction",
                    "-d", "r27_restore", backup)
                self.verify_restore(passwords, tmp)

    def editorial(self, passwords):
        from django.test import Client
        from django.contrib.auth.models import User
        form = dict(**http.PATTERN, series=1, season=1, number=1, title="المفتاح",
                    release_0="", release_1="", _save="save")
        with http.server("r27_test") as base:
            editor = http.Browser(base).login("editor", passwords[0])
            reader = http.Browser(base).login("reader", passwords[1])
            editor.request("/admin/cms/series/add/", 302, name="سر الميناء", _save="save")
            editor.request("/admin/cms/episode/add/", 302, **form)
            http.CMS().hidden(reader)
            editor.request(http.EDIT, 302, **dict(form, release_0="2099-01-01", release_1="18:00:00"))
            reader.request(http.EDIT, 302, **dict(form, title="forbidden"))
            http.CMS().hidden(reader)
            client = Client(HTTP_HOST="127.0.0.1")
            client.force_login(User.objects.get(username="reader"))
            instant = datetime(2099, 1, 1, 18, tzinfo=timezone.utc)
            with patch("cms.models.now", return_value=instant - timedelta(microseconds=1)):
                self.assertEqual(client.get(http.META).status_code, 404)
            with patch("cms.models.now", return_value=instant):
                self.assertEqual(client.get(http.META).json()["meta"]["videos"][0]["title"], "المفتاح")
                self.assertEqual(client.get(http.FILE).status_code, 200)
            editor.request(http.EDIT, 302, **dict(form, release_0="2000-01-01", release_1="18:00:00"))
            for denied in (editor, http.Browser(base)):
                for path in (http.CAT, http.META, http.STREAM, http.FILE):
                    denied.request(path, 403)
            http.CMS().visible(reader)

    def race(self):
        from cms.models import Episode
        from django.db import IntegrityError, connections, transaction
        ready = Barrier(2, timeout=8)

        def insert():
            try:
                with transaction.atomic():
                    ready.wait()
                    Episode.objects.create(series_id=1, season=1, number=2, title="مسودة")
                return "inserted"
            except IntegrityError as error:
                if error.__cause__.sqlstate != "23505":
                    raise
                return "duplicate"
            finally:
                connections.close_all()

        with ThreadPoolExecutor(max_workers=2) as workers:
            results = [workers.submit(insert) for _ in range(2)]
            self.assertCountEqual([job.result() for job in results], ["inserted", "duplicate"])
        self.assertEqual(Episode.objects.filter(number=2).count(), 1)

    def verify_restore(self, passwords, tmp):
        with http.server("r27_restore") as base:
            reader = http.Browser(base).login("reader", passwords[1])
            http.CMS().visible(reader)
            editor = http.Browser(base).login("editor", passwords[0])
            editor.request(http.EDIT, 302, series=1, season=1, number=1,
                           title="المفتاح", release_0="", release_1="", _save="save")
            http.CMS().hidden(reader)
        with psycopg.connect(host=tmp, dbname="r27_restore", user="r27_app", port=5432) as db:
            self.assertEqual(db.execute("SELECT count(*) FROM cms_episode").fetchone(), (2,))
            actions = {row[0] for row in db.execute("SELECT action FROM cms_audit")}
            self.assertTrue({"episode.schedule", "episode.publish", "episode.withdraw"} <= actions)
        # Withdrawing in the restored copy must not change the original.
        with http.server("r27_test") as base:
            http.CMS().visible(http.Browser(base).login("reader", passwords[1]))


if __name__ == "__main__":
    os.chdir(Path(__file__).parent)
    os.umask(0o077)
    for key in list(os.environ):
        if key.startswith(("PG", "R27_", "DJANGO_")):
            del os.environ[key]
    main()
