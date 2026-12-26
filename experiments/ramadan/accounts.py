# SPDX-License-Identifier: GPL-3.0-only
import os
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


if __name__ == "__main__":
    create(getpass("Local editor: "), getpass("Local reader: "))
