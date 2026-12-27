# SPDX-License-Identifier: GPL-3.0-only
import django.core.validators
from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('cms', '0002_episode_announce'),
    ]

    operations = [
        migrations.CreateModel(
            name='LiveChannel',
            fields=[
                ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
                ('name', models.CharField(max_length=120, verbose_name='اسم القناة')),
                ('group', models.CharField(max_length=80, verbose_name='المجموعة')),
                ('position', models.PositiveIntegerField(validators=[django.core.validators.MinValueValidator(1)], verbose_name='ترتيب العرض')),
                ('published', models.BooleanField(default=False, help_text='المصدر الوحيد مقطع اختبار صامت مولّد محليًا', verbose_name='منشورة')),
            ],
            options={
                'verbose_name': 'قناة تجريبية',
                'verbose_name_plural': 'قنوات تجريبية',
                'ordering': ('position', 'id'),
                'permissions': [('watch_channels', 'Read published synthetic channels')],
            },
        ),
    ]
