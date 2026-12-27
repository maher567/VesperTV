# SPDX-License-Identifier: GPL-3.0-only
"""Exercise the historical CMS schema in the disposable PostgreSQL cluster."""
import sys
from datetime import datetime, timezone

from django.contrib.auth.models import User
from django.core.management import call_command
from django.db import connection
from django.db.migrations.executor import MigrationExecutor


def verify_backend():
    if connection.vendor != "postgresql":
        raise RuntimeError("Expected PostgreSQL")
    with connection.cursor() as cursor:
        cursor.execute("SELECT current_database(), current_user, inet_server_addr(), "
                       "current_setting('is_superuser'), current_setting('server_version_num')")
        db, role, address, privileged, version = cursor.fetchone()
    if (db, role, address, privileged, int(version) // 10000) != (
            "r27_test", "r27_app", None, "off", 17):
        raise RuntimeError("Unexpected schedule database")
    return version


def snapshot(apps):
    def rows(model, *fields):
        return list(apps.get_model("cms", model).objects.order_by("id").values_list(*fields))

    return (
        rows("Series", "id", "name"),
        rows("Episode", "id", "series_id", "season", "number", "title", "release"),
        rows("Audit", "id", "actor", "target", "action", "at"),
        [(u.pk, u.username, u.is_active, u.is_staff, u.is_superuser, u.get_all_permissions())
         for u in User.objects.order_by("pk")],
    )


def upgrade(secret, password):
    import accounts
    from django.apps import apps
    from cms.models import Episode

    version = verify_backend()
    for target in [("auth",), ("admin",), ("sessions",), ("cms", "0001")]:
        call_command("migrate", *target, interactive=False, verbosity=0)
    initial = ("cms", "0001_initial")
    latest = ("cms", "0002_episode_announce")
    executor = MigrationExecutor(connection)
    if initial not in executor.loader.applied_migrations or latest in executor.loader.applied_migrations:
        raise RuntimeError("Expected 0001 only")
    old = executor.loader.project_state([initial]).apps
    accounts.create(secret, password)
    series = old.get_model("cms", "Series").objects.create(name="سر الميناء")
    episodes = old.get_model("cms", "Episode").objects
    draft = episodes.create(series=series, season=1, number=1, title="المفتاح")
    episodes.create(series=series, season=1, number=2, title="الغد",
                    release=datetime(2027, 2, 10, 22, 30, tzinfo=timezone.utc))
    old.get_model("cms", "Audit").objects.create(
        actor=User.objects.get(username="editor").pk, action="episode.create", target=draft.pk)
    before = snapshot(old)
    call_command("migrate", "cms", "0002", interactive=False, verbosity=0)
    connection.close()
    if (verify_backend() != version or latest not in MigrationExecutor(connection).loader.applied_migrations
            or before != snapshot(apps) or Episode.objects.filter(announce=True).exists()):
        raise RuntimeError("Upgrade changed rows, access or disclosure defaults")
    print(f"PostgreSQL {version}, Unix socket, limited role: 0001 -> 0002; "
          "draft, scheduled episode, audit and roles preserved; no announcements", file=sys.stderr)
