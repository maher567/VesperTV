# SPDX-License-Identifier: GPL-3.0-only
from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('cms', '0005_channel_window'),
    ]

    operations = [
        migrations.AddField(
            model_name='episode',
            name='ends',
            field=models.DateTimeField(blank=True, null=True, verbose_name='نهاية الإتاحة UTC (غير مشمولة)'),
        ),
        migrations.AddField(
            model_name='episode',
            name='provenance',
            field=models.CharField(blank=True, choices=[('r27-testsrc-v1', 'نمط اختبار صامت مولّد محليًا بواسطة المشروع')], max_length=24, verbose_name='منشأ المادة'),
        ),
        migrations.AddField(
            model_name='episode',
            name='starts',
            field=models.DateTimeField(blank=True, null=True, verbose_name='بداية الإتاحة UTC'),
        ),
        migrations.AlterField(
            model_name='episode',
            name='announce',
            field=models.BooleanField(default=False, verbose_name='أعلن رقم الموسم والحلقة وموعد الإتاحة دون اسم المسلسل حتى يتاح'),
        ),
    ]
