# SPDX-License-Identifier: GPL-3.0-only
from django.core.exceptions import ValidationError
from django.db import models
from django.db.models.functions import Greatest
from django.utils.timezone import now
from django.core.validators import MinValueValidator


class Series(models.Model):
    name = models.CharField("اسم المسلسل", max_length=120)

    class Meta:
        verbose_name = "مسلسل"
        verbose_name_plural = "مسلسلات"
        permissions = [("watch", "Read the published Media Hub catalog")]


class SyntheticWindow(models.Model):
    class Meta:
        abstract = True

    GENERATED = "r27-testsrc-v1"
    provenance = models.CharField("منشأ المادة", max_length=24, blank=True,
        choices=[(GENERATED, "نمط اختبار صامت مولّد محليًا بواسطة المشروع")])
    starts = models.DateTimeField("بداية الإتاحة UTC", null=True, blank=True)
    ends = models.DateTimeField("نهاية الإتاحة UTC (غير مشمولة)", null=True, blank=True)

    def clean(self):
        super().clean()
        if self.published and (self.provenance != self.GENERATED or not self.starts or not self.ends):
            raise ValidationError("يتطلب النشر توثيق المنشأ وتحديد بداية الإتاحة ونهايتها.")
        if self.starts and self.ends and self.ends <= self.starts:
            raise ValidationError("يجب أن تسبق بداية الإتاحة نهايتها.")

    def availability(self):
        if self.provenance != self.GENERATED:
            return "المنشأ غير موثّق"
        if not self.starts or not self.ends or self.ends <= self.starts:
            return "فترة الإتاحة غير صالحة"
        instant = now()
        if instant < self.starts:
            return "لم تبدأ الإتاحة"
        if instant >= self.ends:
            return "انتهت الإتاحة"
        return "متاحة" if self.published else "مسودة"

    availability.short_description = "الإتاحة"

class Episode(SyntheticWindow):
    @property
    def published(self):
        return self.release is not None

    def clean(self):
        super().clean()
        if self.release and self.ends and self.release >= self.ends:
            raise ValidationError("يجب أن يسبق موعد النشر نهاية الإتاحة.")

    def availability(self):
        if self.release and self.ends and self.release >= self.ends:
            return "النشر خارج فترة الإتاحة"
        status = super().availability()
        if status == "متاحة" and self.release > now():
            return "مجدولة"
        return status

    availability.short_description = "الإتاحة"

    series = models.ForeignKey(Series, on_delete=models.PROTECT, verbose_name="المسلسل")
    season = models.PositiveIntegerField("الموسم", validators=[MinValueValidator(1)])
    number = models.PositiveIntegerField("الحلقة", validators=[MinValueValidator(1)])
    title = models.CharField("العنوان", max_length=120)
    release = models.DateTimeField("موعد النشر UTC", null=True, blank=True,
                                   help_text="اتركه فارغًا للمسودة أو لإلغاء النشر")

    announce = models.BooleanField(
        "أعلن رقم الموسم والحلقة وموعد الإتاحة دون اسم المسلسل حتى يتاح", default=False)

    def save(self, *args, **kwargs):
        if self.release is None:
            self.announce = False
        super().save(*args, **kwargs)

    @classmethod
    def schedule(cls):
        instant = now()
        rows = cls._eligible(instant).filter(announce=True).select_related("series")
        upcoming = rows.filter(due__gt=instant).order_by("due", "pk")[:10]
        recent = rows.filter(due__lte=instant).order_by("-due", "pk")[:10]
        return [dict(series=e.series.name if e.due <= instant else "عرض قادم",
                     season=e.season, episode=e.number,
                     utc=e.due.isoformat(), available=e.due <= instant)
                for e in [*upcoming, *recent]]

    @classmethod
    def _eligible(cls, instant):
        return cls.objects.filter(
            provenance=cls.GENERATED, starts__isnull=False, release__isnull=False,
            ends__gt=instant, starts__lt=models.F("ends"), release__lt=models.F("ends"),
        ).annotate(due=Greatest("release", "starts"))

    class Meta:
        verbose_name = "حلقة"
        verbose_name_plural = "حلقات"
        unique_together = ("series", "season", "number")

    @classmethod
    def visible(cls):
        instant = now()
        return cls._eligible(instant).filter(due__lte=instant).order_by("season", "number")


class Audit(models.Model):
    at = models.DateTimeField(auto_now_add=True)
    actor = models.PositiveIntegerField(null=True)
    action = models.CharField(max_length=32)
    target = models.PositiveIntegerField(null=True)


class LiveChannel(SyntheticWindow):
    @classmethod
    def visible(cls):
        instant = now()
        return cls.objects.filter(published=True, provenance=cls.GENERATED,
                                  starts__lte=instant, ends__gt=instant)

    name = models.CharField("اسم القناة", max_length=120)
    group = models.CharField("المجموعة", max_length=80)
    position = models.PositiveIntegerField("ترتيب العرض", validators=[MinValueValidator(1)])
    published = models.BooleanField("منشورة", default=False,
                                    help_text="المصدر الوحيد مقطع اختبار صامت مولّد محليًا")

    class Meta:
        verbose_name = "قناة تجريبية"
        verbose_name_plural = "قنوات تجريبية"
        ordering = ("position", "id")
        permissions = [("watch_channels", "Read published synthetic channels")]


class SeriesArt(models.Model):
    series = models.ForeignKey(Series, on_delete=models.CASCADE)
    slot = models.CharField(max_length=10, choices=[("cover", "cover"), ("backdrop", "backdrop")])
    source = models.CharField(max_length=32)
    license_code = models.CharField(max_length=32)
    data = models.BinaryField()

    class Meta:
        unique_together = ("series", "slot")
