# SPDX-License-Identifier: GPL-3.0-only
"""Disposable Django process controlled by the Flutter integration test."""
import os
import secrets
import subprocess
import sys
import tempfile
from pathlib import Path
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from acceptance import PATTERN, Browser, EDIT, server


@contextmanager
def timed_server(clock, delay=None):
    # Only the test subprocess can set the publication clock, via stdin.
    from django.core.wsgi import get_wsgi_application
    from threading import Thread
    from unittest.mock import patch
    from manage import Quiet, make_server
    from wsgiref.simple_server import WSGIServer
    from socketserver import ThreadingMixIn

    class Concurrent(ThreadingMixIn, WSGIServer):
        pass

    django_app = get_wsgi_application()

    def serve(env, start):
        response = django_app(env, start)
        if (delay and delay.armed.is_set() and env["PATH_INFO"] in ("/art/r27-s1/backdrop", "/art/r27-s1/cover")
                and response.status_code == 200):
            delay.armed.clear()
            delay.held.set()
            if delay.resume.wait(12):
                delay.released.set()
        return response

    with patch("cms.models.now", side_effect=lambda: clock[0]), make_server(
            "127.0.0.1", 0, serve, server_class=Concurrent if delay else WSGIServer, handler_class=Quiet) as http:
        worker = Thread(target=http.serve_forever)
        worker.start()
        try:
            yield f"http://127.0.0.1:{http.server_port}"
        finally:
            http.shutdown()
            worker.join()


@contextmanager
def window_server(sequence, clock, delay):
    from unittest.mock import patch
    os.environ["R27_WINDOW"] = "1"
    with patch("cms.hls.sequence", side_effect=lambda: sequence[0]), timed_server(clock, delay) as base:
        yield base


def run(db, schedule=False, window=False, expiry=False):
    from threading import Event
    from types import SimpleNamespace
    delay = SimpleNamespace(armed=Event(), held=Event(), resume=Event(), released=Event()) if expiry else None
    os.environ["R27_DB"] = str(db)
    upgrading = schedule and "R27_PG_SOCKET" in os.environ
    if not upgrading:
        subprocess.run([sys.executable, "manage.py", "migrate", "--noinput", "-v0"], check=True)
    import accounts
    from django.contrib.auth.models import Permission, User
    from django.contrib.sessions.models import Session
    from django.db import connections

    secret = secrets.token_urlsafe(24)
    password = input()
    if upgrading:
        from schedule_upgrade import upgrade
        upgrade(secret, password)
        from django.core.management import call_command
        call_command("migrate", interactive=False, verbosity=0)
    else:
        accounts.create(secret, password)
    reader = User.objects.get(username="reader")
    watch = Permission.objects.get(content_type__app_label="cms", codename="watch")
    form = dict(**PATTERN, series=1, season=1, number=1, title="المفتاح", release_0="",
                release_1="", _save="save")
    instant = datetime(2027, 2, 9, 22, 30, tzinfo=timezone.utc)
    clock = [instant - timedelta(microseconds=1)]
    sequence = [0]
    port = 0
    while True:
        with (window_server(sequence, clock, delay) if window else
              timed_server(clock) if schedule else server(db, port)) as base:
            if not port:
                port = int(base.split(":")[-1])
                editor = Browser(base).login("editor", secret)
                if upgrading:
                    probe = Browser(base).login("reader", password)
                    probe.request(EDIT, 302, **dict(form, announce="on", release_0="2000-01-01",
                                                   release_1="12:00:00"))
                    if probe.read("/schedule.json")["slots"] or probe.read("/catalog/series/ramadan.json")["metas"]:
                        raise RuntimeError("Reader changed preserved rows")
                    probe.request("/stream/series/r27-e2.json", 404)
                else:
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
                if expiry and action in ("lastTick", "expiry", "expired"):
                    clock[0] = datetime(2100, 1, 1, tzinfo=timezone.utc) + timedelta(
                        microseconds={"lastTick": -1, "expiry": 0, "expired": 1}[action])
                elif expiry and action == "holdArt":
                    delay.armed.set()
                elif expiry and action == "held":
                    if not delay.held.wait(0.05):
                        print("pending", flush=True)
                        continue
                elif expiry and action == "resumeArt":
                    delay.resume.set()
                    if not delay.released.wait(2):
                        raise RuntimeError("Old image response not released")
                elif schedule and action in ("announce", "due", "later"):
                    probe = Browser(base).login("reader", password)
                    if action == "announce":
                        clock[0] = instant - timedelta(microseconds=1)
                        fields = dict(form, release_0="2027-02-09", release_1="22:30:00")
                        editor.request(EDIT, 302, **fields)
                        if probe.read("/schedule.json")["slots"]:
                            raise RuntimeError("Unannounced release leaked")
                        editor.request(EDIT, 302, **fields, announce="on")
                        editor.request("/schedule.json", 403)
                        Browser(base).request("/schedule.json", 403)
                        probe.request("/meta/series/r27-s1.json", 404)
                        probe.request("/stream/series/r27-e1.json", 404)
                        probe.request("/media/r27-e1.mp4", 404)
                    else:
                        clock[0] = instant + timedelta(microseconds=int(action == "later"))
                        probe.request("/stream/series/r27-e1.json")
                    if probe.read("/schedule.json")["slots"] != [
                            dict(series="عرض قادم" if action == "announce" else "سر الميناء", season=1, episode=1,
                                 utc=instant.isoformat(), available=action != "announce")]:
                        raise RuntimeError("Incorrect schedule or extra fields")
                elif window and action == "advance":
                    sequence[0] += 1
                elif action == "channels":
                    accounts.enable_channels()
                    for title, group, position, published in [
                            ("شروق", "طبيعة", 20, True), ("قمر", "سماء", 10, True),
                            ("مسودة مخفية", "سرية", 1, False)]:
                        fields = dict(**PATTERN, name=title, group=group, position=position, _save="save")
                        if published:
                            fields["published"] = "on"
                        editor.request("/admin/cms/livechannel/add/", 302, **fields)
                elif action == "withdrawChannel":
                    editor.request("/admin/cms/livechannel/2/change/", 302,
                                   name="قمر", group="سماء", position=10, _save="save")
                elif action == "revokeChannels":
                    reader.user_permissions.remove(Permission.objects.get(
                        content_type__app_label="cms", codename="watch_channels"))
                elif action == "pages":
                    from cms.models import Series, Episode
                    from django.utils.timezone import now
                    titles = Series.objects.bulk_create([
                        Series(name=f"مسلسل تجريبي {n}") for n in range(2, 53)])
                    Episode.objects.bulk_create([
                        Episode(provenance=PATTERN["provenance"],
                                starts=datetime(2000, 1, 1, tzinfo=timezone.utc),
                                ends=datetime(2100, 1, 1, tzinfo=timezone.utc), series=title, season=1, number=1, release=now(),
                                title=f"قصة {title.pk}") for title in titles])
                elif action == "hideLast":
                    from cms.models import Audit, Episode
                    episode = Episode.objects.get(series_id=52, number=1)
                    editor.request(f"/admin/cms/episode/{episode.pk}/change/", 302,
                                   **dict(form, series=52, title=episode.title))
                    if not Audit.objects.filter(action="episode.withdraw", target=episode.pk).exists():
                        raise RuntimeError("Missing editor withdrawal")
                    probe = Browser(base).login("reader", password)
                    probe.request(f"/stream/series/r27-e{episode.pk}.json", 404)
                    probe.request(f"/media/r27-e{episode.pk}.mp4", 404)
                elif action == "art":
                    from cms.patterns import SOURCE, LICENSE, SAMPLES, sample
                    from urllib.request import Request
                    csrf = next(c.value for c in editor.jar if c.name == "r27csrf")
                    for series in ((1,) if expiry else (1, 2, 3)):
                        for slot, (name, mime, *_) in SAMPLES.items():
                            if not expiry and series == 1 and slot == "backdrop":
                                continue  # published title with one missing image
                            req = Request(f"{base}/admin/desk/series/{series}/art/", data=sample(slot),
                                          headers={"X-CSRFToken": csrf, "Content-Type": mime,
                                                   "X-Art-Slot": slot, "X-Art-Name": name,
                                                   "X-Art-Source": SOURCE, "X-Art-License": LICENSE})
                            with editor.http.open(req, timeout=8) as reply:
                                if reply.code != 204:
                                    raise RuntimeError("Artwork upload failed")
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
    os.umask(0o077)
    for key in list(os.environ):
        if key.startswith(("PG", "DJANGO_")) or (key.startswith("R27_") and key not in ("R27_VIDEO", "R27_LARGE_CLIP", "R27_HLS")):
            del os.environ[key]
    if sys.argv[1:] in (["--postgres"], ["--schedule", "--postgres"]):
        from postgres_acceptance import cluster
        with tempfile.TemporaryDirectory(prefix="r27-pg-", dir="/tmp") as temp:
            os.environ.update(R27_PG_SOCKET=temp, HOME=temp)
            with tempfile.TemporaryDirectory(prefix="reader-data-") as data, cluster(
                    Path(temp), data_root=Path(data)):
                try:
                    run("r27_test", schedule="--schedule" in sys.argv)
                finally:
                    from django.db import connections
                    connections.close_all()
    elif sys.argv[1:] == ["--expiry"]:
        with tempfile.TemporaryDirectory() as temp:
            run(Path(temp) / "cms.sqlite3", schedule=True, window=True, expiry=True)
    elif sys.argv[1:] in ([], ["--schedule"], ["--window"]):
        with tempfile.TemporaryDirectory() as temp:
            run(Path(temp) / "cms.sqlite3", schedule="--schedule" in sys.argv, window="--window" in sys.argv)
    else:
        sys.exit("Use [--schedule] [--postgres]")
