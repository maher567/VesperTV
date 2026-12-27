# SPDX-License-Identifier: GPL-3.0-only
"""Opt-in Linux acceptance cluster only. No DSN, password or network host."""
import os
import re
import stat
from pathlib import Path

from django.core.exceptions import ImproperlyConfigured


def database():
    directory = os.environ["R27_PG_SOCKET"]
    name = os.environ.get("R27_DB")
    if (name not in {"r27_test", "r27_restore"} or
            not re.fullmatch(r"/tmp/r27-pg-[a-z0-9_]+", directory) or
            any(key.startswith("PG") for key in os.environ)):
        raise ImproperlyConfigured("Expected isolated local PostgreSQL fixture")
    info = Path(directory).lstat()
    if (not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid() or
            stat.S_IMODE(info.st_mode) != 0o700):
        raise ImproperlyConfigured("Private socket directory required")
    return {"ENGINE": "django.db.backends.postgresql", "HOST": directory,
            "PORT": 5432, "NAME": name, "USER": "r27_app",
            "OPTIONS": {"connect_timeout": 4, "passfile": str(Path(directory) / "unused.pgpass")}}
