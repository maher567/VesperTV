# SPDX-License-Identifier: GPL-3.0-only
from django.db import models
from django.utils.timezone import now
from django.core.validators import MinValueValidator


class Series(models.Model):
    name = models.CharField("اسم المسلسل", max_length=120)

    class Meta:
        verbose_name = "مسلسل"
        verbose_name_plural = "مسلسلات"
        permissions = [("watch", "Read the published Media Hub catalog")]


class Episode(models.Model):
    series = models.ForeignKey(Series, on_delete=models.PROTECT, verbose_name="المسلسل")
    season = models.PositiveIntegerField("الموسم", validators=[MinValueValidator(1)])
    number = models.PositiveIntegerField("الحلقة", validators=[MinValueValidator(1)])
    title = models.CharField("العنوان", max_length=120)
    release = models.DateTimeField("موعد النشر UTC", null=True, blank=True,
                                   help_text="اتركه فارغًا للمسودة أو لإلغاء النشر")

    class Meta:
        verbose_name = "حلقة"
        verbose_name_plural = "حلقات"
        unique_together = ("series", "season", "number")

    @classmethod
    def visible(cls):
        return cls.objects.filter(release__lte=now()).order_by("season", "number")


class Audit(models.Model):
    at = models.DateTimeField(auto_now_add=True)
    actor = models.PositiveIntegerField(null=True)
    action = models.CharField(max_length=32)
    target = models.PositiveIntegerField(null=True)
