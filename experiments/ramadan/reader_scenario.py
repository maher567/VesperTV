# SPDX-License-Identifier: GPL-3.0-only
"""Disposable Django process controlled by the Flutter integration test."""
import os
import secrets
import subprocess
import sys
import tempfile
from pathlib import Path
from acceptance import Browser, EDIT, server


def run(db):
    os.environ["R27_DB"] = str(db)
    subprocess.run([sys.executable, "manage.py", "migrate", "--noinput", "-v0"], check=True)
    import accounts
    from django.contrib.auth.models import Permission, User
    from django.contrib.sessions.models import Session
    from django.db import connections

    secret = secrets.token_urlsafe(24)
    accounts.create(secret, input())
    reader = User.objects.get(username="reader")
    watch = Permission.objects.get(content_type__app_label="cms", codename="watch")
    form = dict(series=1, season=1, number=1, title="المفتاح", release_0="",
                release_1="", _save="save")
    port = 0
    while True:
        with server(db, port) as base:
            if not port:
                port = int(base.split(":")[-1])
                editor = Browser(base).login("editor", secret)
                editor.request("/admin/cms/series/add/", 302, name="سر الميناء", _save="save")
                editor.request("/admin/cms/episode/add/", 302, **form)
                print(port, flush=True)
            else:
                print("restart", flush=True)
            for line in sys.stdin:
                action = line.strip()
                if action == "restart":
                    break
                if action == "stop":
                    return
                if action == "pages":
                    from cms.models import Series, Episode
                    from django.utils.timezone import now
                    titles = Series.objects.bulk_create([
                        Series(name=f"مسلسل تجريبي {n}") for n in range(2, 53)])
                    Episode.objects.bulk_create([
                        Episode(series=title, season=1, number=1, release=now(),
                                title=f"قصة {title.pk}") for title in titles])
                elif action == "hideLast":
                    from cms.models import Episode
                    Episode.objects.filter(series_id=52).update(release=None)
                elif action == "expand":
                    for name in ("ظل النخيل", "ليالي القمر"):
                        editor.request("/admin/cms/series/add/", 302, name=name, _save="save")
                    for series, number, title in [(2, 1, "الوعد"), (2, 2, "المسافر"),
                                                  (3, 1, "الرسالة"), (3, 2, "اللقاء")]:
                        fields = dict(form, series=series, number=number, title=title,
                                      release_0="2000-02-09", release_1="18:00:00")
                        editor.request("/admin/cms/episode/add/", 302, **fields)
                elif action in ("publish", "withdraw"):
                    fields = form if action == "withdraw" else dict(
                        form, release_0="2000-02-09", release_1="18:00:00")
                    editor.request(EDIT, 302, **fields)
                elif action == "revoke":
                    reader.user_permissions.remove(watch)
                elif action == "grant":
                    reader.user_permissions.add(watch)
                elif action == "beforeLogout":
                    count = Session.objects.count()
                elif action == "afterLogout":
                    if Session.objects.count() != count - 1:
                        raise RuntimeError("Session was not deleted")
                else:
                    raise ValueError("Unknown fixture operation")
                print(action, flush=True)
            else:
                return
            connections.close_all()


if __name__ == "__main__":
    os.chdir(Path(__file__).parent)
    with tempfile.TemporaryDirectory() as temp:
        run(Path(temp) / "cms.sqlite3")
