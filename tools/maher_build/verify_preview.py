#!/usr/bin/env python3
"""Verify a Maher Windows preview independently, without extracting it."""
import argparse
import hashlib
import json
import re
import stat
from pathlib import Path, PurePosixPath
from zipfile import ZipFile

HEX = re.compile(r"[0-9a-f]{64}")
REV = re.compile(r"[0-9a-f]{40}")
REQUIRED = {"MaherStreamPro.exe", "flutter_windows.dll", "data/app.so",
            "SOURCE.txt", "LICENSE"}

def digest(stream):
    h = hashlib.sha256()
    for block in iter(lambda: stream.read(1024 * 1024), b""):
        h.update(block)
    return h.hexdigest()

def safe_name(name):
    parts = name.rstrip("/").split("/")
    if not name or "\\" in name or ":" in name or any(
        p in ("", ".", "..") or p.endswith((" ", ".")) for p in parts
    ):
        raise ValueError(f"Unsafe archive path: {name!r}")
    if PurePosixPath(name).is_absolute():
        raise ValueError("Absolute archive path")
    return name.rstrip("/")

def verify(archive, revision=None):
    archive = Path(archive)
    sidecar = archive.with_name(archive.name + ".sha256")
    expected = sidecar.read_text(encoding="ascii").strip().split("  ", 1)
    if len(expected) != 2 or not HEX.fullmatch(expected[0]) or expected[1] != archive.name:
        raise ValueError("Invalid archive checksum sidecar")
    with archive.open("rb") as stream:
        if digest(stream) != expected[0]:
            raise ValueError("Archive SHA-256 mismatch")
    with ZipFile(archive) as z:
        names = {}
        folded = set()
        for item in z.infolist():
            name = safe_name(item.filename)
            if name.casefold() in folded or stat.S_ISLNK(item.external_attr >> 16):
                raise ValueError("Duplicate case-insensitive path or symbolic link")
            folded.add(name.casefold())
            if not item.is_dir():
                names[name] = item
        manifest_name = "preview-manifest.json"
        if manifest_name not in names or names[manifest_name].file_size > 16 * 1024 * 1024:
            raise ValueError("Missing or oversized manifest")
        m = json.loads(z.read(names[manifest_name]).decode("utf-8-sig"))
        if (m.get("product") != "Maher Stream Pro" or
            m.get("platform") != "windows-x64" or
            m.get("status") != "local-test-preview" or
            not REV.fullmatch(m.get("revision", ""))):
            raise ValueError("Invalid preview identity")
        if revision is not None and m["revision"] != revision:
            raise ValueError("Source revision mismatch")
        if archive.name != f"MaherStreamPro-windows-x64-preview-{m['revision'][:12]}.zip":
            raise ValueError("Archive name does not match revision")
        declared = set()
        for row in m["files"]:
            name = safe_name(row["path"])
            if name in declared or name not in names or name == manifest_name:
                raise ValueError(f"Invalid manifest entry: {name}")
            declared.add(name)
            item = names[name]
            if type(row["bytes"]) is not int or row["bytes"] != item.file_size:
                raise ValueError(f"File size mismatch: {name}")
            if not HEX.fullmatch(row["sha256"]):
                raise ValueError(f"Invalid file hash: {name}")
            with z.open(item) as stream:
                if digest(stream) != row["sha256"]:
                    raise ValueError(f"File hash mismatch: {name}")
        if declared != set(names) - {manifest_name} or not REQUIRED <= declared:
            raise ValueError("Missing or undeclared bundle files")
        if not any(n.startswith("data/flutter_assets/") for n in declared):
            raise ValueError("Flutter assets missing")
        return {"revision": m["revision"], "files": len(declared),
                "sha256": expected[0], "bytes": archive.stat().st_size}

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--revision")
    args = parser.parse_args()
    print(json.dumps(verify(args.archive, args.revision), indent=2))
