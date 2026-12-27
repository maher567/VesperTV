# SPDX-License-Identifier: GPL-3.0-only
import django.db.models.deletion
from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('cms', '0003_livechannel'),
    ]

    operations = [
        migrations.CreateModel(
            name='SeriesArt',
            fields=[
                ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
                ('slot', models.CharField(choices=[('cover', 'cover'), ('backdrop', 'backdrop')], max_length=10)),
                ('source', models.CharField(max_length=32)),
                ('license_code', models.CharField(max_length=32)),
                ('data', models.BinaryField()),
                ('series', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, to='cms.series')),
            ],
            options={
                'unique_together': {('series', 'slot')},
            },
        ),
    ]
