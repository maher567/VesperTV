import json
import unittest
from datetime import timedelta
from http.client import HTTPConnection
from threading import Thread

from adapter import CATALOG, META, START, server

WATCH = "Bearer fixture-watch"
EDIT = "Bearer fixture-edit"
STREAM = "/stream/series/r27-e2.json"
MEDIA = "/media/r27-e2.wav"


class Contract(unittest.TestCase):
    def setUp(self):
        self.now = START - timedelta(seconds=1)
        self.events = []
        self.app = server(lambda: self.now, self.events.append)
        worker = Thread(target=self.app.serve_forever, args=(0.01,))
        worker.start()
        self.addCleanup(self.app.server_close)
        self.addCleanup(worker.join)
        self.addCleanup(self.app.shutdown)

    def call(self, path, token=WATCH, status=200, method="GET"):
        conn = HTTPConnection(*self.app.server_address, timeout=2)
        try:
            headers = {"Authorization": token} if token else {}
            conn.request(method, path, headers=headers)
            response = conn.getresponse()
            body = response.read()
            self.assertEqual(response.status, status)
            self.assertEqual(response.getheader("Cache-Control"), "no-store")
            if status != 200:
                self.assertEqual(json.loads(body), {"error": status})
            if response.getheader("Content-Type") == "audio/wav":
                return body
            return json.loads(body)
        finally:
            conn.close()

    def schedule(self):
        self.call("/editor/schedule", EDIT, method="POST")

    def test_publication_boundary(self):
        self.schedule()
        self.assertEqual(self.call("/manifest.json")["catalogs"][0]["id"], "ramadan")
        self.assertEqual(self.call(CATALOG)["metas"][0]["id"], "r27-demo")
        self.assertEqual(len(self.call(META)["meta"]["videos"]), 1)
        self.call(STREAM, status=404)
        self.call(MEDIA, status=404)
        self.now = START
        self.assertEqual(self.call(CATALOG)["metas"][0]["name"], "حكايات المساء")
        videos = self.call(META)["meta"]["videos"]
        self.assertEqual([v["id"] for v in videos], ["r27-e1", "r27-e2"])
        link = self.call(STREAM)["streams"][0]["url"]
        self.assertEqual(link, f"http://127.0.0.1:{self.app.server_port}{MEDIA}")
        self.assertTrue(self.call(MEDIA).startswith(b"RIFF"))

    def test_no_editor_approval(self):
        self.now = START + timedelta(days=1)
        for token in (None, WATCH):
            self.call("/editor/schedule", token, 403, "POST")
        self.assertEqual(len(self.call(META)["meta"]["videos"]), 1)
        self.call(STREAM, status=404)
        self.call(MEDIA, status=404)

    def test_viewer_entitlement_required_even_with_known_path(self):
        self.schedule()
        for self.now in (START - timedelta(seconds=1), START):
            for token in (None, EDIT, "Bearer fixture-denied"):
                for path in (CATALOG, META, STREAM, MEDIA):
                    self.call(path, token, 403)

    def test_audit_allowlist(self):
        self.schedule()
        self.call(STREAM, status=404)
        self.now = START
        self.call(STREAM)
        self.call(MEDIA + "?token=private-marker", "Bearer private-marker", 403)
        self.assertEqual([e["status"] for e in self.events], [200, 404, 200, 403])
        for event in self.events:
            self.assertEqual(set(event), {"at", "role", "action", "status"})
        for text in ("private-marker", "fixture-", "Bearer", "http://", "/media/"):
            self.assertNotIn(text, json.dumps(self.events))
