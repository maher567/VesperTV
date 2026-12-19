import hashlib
import json
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile
from verify_preview import verify, REQUIRED

REV = "a" * 40

class PreviewVerificationTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.path = Path(self.temp.name) / f"MaherStreamPro-windows-x64-preview-{REV[:12]}.zip"
        self.payload = {name: b"fixture" for name in REQUIRED | {"data/flutter_assets/assets/test"}}

    def write(self, *, extra=None, bad_hash=False):
        rows = [{"path": name, "bytes": len(data),
                 "sha256": "0"*64 if bad_hash else hashlib.sha256(data).hexdigest()}
                for name, data in self.payload.items()]
        with ZipFile(self.path, "w") as z:
            for name, data in self.payload.items():
                z.writestr(name, data)
            z.writestr("preview-manifest.json", json.dumps({
                "product": "Maher Stream Pro", "revision": REV,
                "platform": "windows-x64", "status": "local-test-preview", "files": rows}))
            if extra:
                z.writestr(extra, b"unexpected")
        self.path.with_name(self.path.name+".sha256").write_text(
            hashlib.sha256(self.path.read_bytes()).hexdigest()+"  "+self.path.name+"\n", encoding="ascii")

    def test_valid(self):
        self.write()
        self.assertEqual(verify(self.path, REV)["files"], len(self.payload))

    def test_mismatch_revision(self):
        self.write()
        with self.assertRaises(ValueError):
            verify(self.path, "b"*40)

    def test_reject_undeclared_traversal_and_case_collision(self):
        for name in ("extra.dll", "../evil.dll", "maherstreampro.exe", "C:/evil.dll"):
            self.write(extra=name)
            with self.subTest(name=name), self.assertRaises(ValueError):
                verify(self.path)

    def test_reject_payload_digest_mismatch_even_with_valid_outer_hash(self):
        self.write(bad_hash=True)
        with self.assertRaises(ValueError):
            verify(self.path)

    def test_reject_archive_digest_mismatch(self):
        self.write()
        with self.path.open("ab") as stream:
            stream.write(b"changed")
        with self.assertRaises(ValueError):
            verify(self.path)

if __name__ == "__main__":
    unittest.main()
