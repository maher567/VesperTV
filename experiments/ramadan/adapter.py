"""Loopback-only Media Hub contract fixture. No real accounts or media."""
import io
import json
import sys
import wave
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, HTTPServer

START = datetime(2027, 2, 10, 18, tzinfo=timezone.utc)
SHOW = dict(id="r27-demo", type="series", name="حكايات المساء")
EP1 = dict(id="r27-e1", season=1, episode=1, title="البداية",
           released="2027-02-09T18:00:00Z")
EP2 = dict(id="r27-e2", season=1, episode=2, title="اللقاء",
           released=START.isoformat())
MANIFEST = dict(id="local.r27", version="1.0.0", name="رمضان 2027",
                resources=["catalog", "meta", "stream"], types=["series"],
                idPrefixes=["r27-"], catalogs=[
                    dict(type="series", id="ramadan", name="مسلسلات رمضان")])
ROLES = {"Bearer fixture-edit": "editor", "Bearer fixture-watch": "viewer"}
CATALOG = "/catalog/series/ramadan.json"
META = "/meta/series/r27-demo.json"


def silence():
    buffer = io.BytesIO()
    with wave.open(buffer, "wb") as audio:
        audio.setparams((1, 1, 8000, 0, "NONE", ""))
        audio.writeframes(bytes([128]) * 8000)
    return buffer.getvalue()


class Adapter:
    def __init__(self, clock, audit):
        self.clock = clock
        self.audit = audit
        self.scheduled = False

    def request(self, method, path, authorization, base):
        now = self.clock()
        role = ROLES.get(authorization, "guest")

        def reply(action, status, body=None):
            # Never log input paths, headers, payloads or media URLs.
            self.audit(dict(at=now.isoformat(), role=role, action=action,
                            status=status))
            return status, body if body is not None else {"error": status}

        if method == "POST" and path == "/editor/schedule":
            if role != "editor":
                return reply("schedule-e2", 403)
            self.scheduled = True
            return reply("schedule-e2", 200, {"publish_at": EP2["released"]})
        if method != "GET":
            return reply("unknown", 404)
        if role != "viewer":
            return reply("read", 403)
        visible = [EP1] if now >= datetime.fromisoformat(EP1["released"]) else []
        if self.scheduled and now >= START:
            visible.append(EP2)
        if path == "/manifest.json":
            return reply("manifest", 200, MANIFEST)
        if path in (CATALOG, "/catalog/series/ramadan/skip=1.json"):
            return reply("catalog", 200, {"metas": [
                SHOW] if visible and path == CATALOG else []})
        if path == META and visible:
            return reply("meta", 200, {"meta": dict(SHOW, videos=visible)})
        for video in (EP1, EP2):
            vid = video["id"]
            media = f"/media/{vid}.wav"
            stream = f"/stream/series/{vid}.json"
            if path in (media, stream):
                action = ("media-" if path == media else "stream-") + vid
                if video not in visible:
                    return reply(action, 404)
                if path == media:
                    return reply(action, 200, silence())
                return reply(action, 200, {"streams": [
                    {"name": "صمت تجريبي", "url": base + media}]})
        return reply("unknown", 404)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass  # BaseHTTPRequestHandler otherwise prints raw URLs.

    def respond(self):
        base = f"http://127.0.0.1:{self.server.server_port}"
        status, data = self.server.adapter.request(
            self.command, self.path, self.headers.get("Authorization"), base)
        audio = isinstance(data, bytes)
        body = data if audio else json.dumps(data, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type", "audio/wav" if audio else "application/json")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    do_GET = do_POST = respond


def server(clock, audit, port=0):
    httpd = HTTPServer(("127.0.0.1", port), Handler)
    httpd.adapter = Adapter(clock, audit)
    return httpd


if __name__ == "__main__":
    def log(event):
        print(json.dumps(event), file=sys.stderr, flush=True)

    if sys.argv[1:] == ["sample"]:
        fixture = Adapter(lambda: START, log)
        base = "http://127.0.0.1:8765"
        fixture.request("POST", "/editor/schedule", "Bearer fixture-edit", base)
        print(json.dumps({p: fixture.request("GET", p, "Bearer fixture-watch", base)[1]
                          for p in ("/manifest.json", CATALOG, META,
                                    "/stream/series/r27-e2.json")}))
    else:
        with server(lambda: datetime.now(timezone.utc), log, 8765) as app:
            app.serve_forever()
