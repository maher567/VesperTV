# SPDX-License-Identifier: GPL-3.0-only
import os
import sys
from getpass import getpass

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "cms.settings")
import django
django.setup()
from django.contrib.auth.models import Permission, User
from django.db import transaction


@transaction.atomic
def create(editor, reader):
    if len(editor) < 16 or len(reader) < 16 or editor == reader:
        raise ValueError("Choose two distinct local passwords of at least 16 characters")
    for name, password, codes in [
        ("editor", editor, ["add_series", "change_series", "add_episode", "change_episode"]),
        ("reader", reader, ["watch"]),
    ]:
        user = User.objects.create_user(name, password=password, is_staff=name == "editor")
        user.user_permissions.set(Permission.objects.filter(
            content_type__app_label="cms", codename__in=codes))


@transaction.atomic
def enable_channels():
    """Explicit opt-in for the two existing local fixture roles after 0003."""
    editor = User.objects.get(username="editor", is_staff=True, is_superuser=False)
    reader = User.objects.get(username="reader", is_staff=False, is_superuser=False)
    if not editor.has_perm("cms.change_episode") or not reader.has_perm("cms.watch"):
        raise ValueError("Expected the existing local editor and reader")
    perms = Permission.objects.filter(content_type__app_label="cms",
                                      content_type__model="livechannel")
    editor.user_permissions.add(perms.get(codename="add_livechannel"),
                                perms.get(codename="change_livechannel"))
    reader.user_permissions.add(perms.get(codename="watch_channels"))


if __name__ == "__main__":
    if sys.argv[1:] == ["--channels"]:
        enable_channels()
    elif len(sys.argv) == 1:
        create(getpass("Local editor: "), getpass("Local reader: "))
    else:
        sys.exit("Use --channels to enable the local channel fixture")
