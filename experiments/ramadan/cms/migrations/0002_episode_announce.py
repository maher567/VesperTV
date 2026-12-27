# SPDX-License-Identifier: GPL-3.0-only
from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('cms', '0001_initial'),
    ]

    operations = [
        migrations.AddField(
            model_name='episode',
            name='announce',
            field=models.BooleanField(default=False, verbose_name='أعلن اسم المسلسل ورقم الموسم والحلقة وموعدها للقرّاء'),
        ),
    ]
