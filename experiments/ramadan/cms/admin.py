# SPDX-License-Identifier: GPL-3.0-only
from django.contrib import admin
from django.utils import timezone
from .models import Audit, Episode, Series

admin.site.site_header = "تحرير رمضان · محلي"


class Editorial(admin.ModelAdmin):
    def save_model(self, request, obj, form, change):
        super().save_model(request, obj, form, change)
        action = "edit" if change else "create"
        if isinstance(obj, Episode) and "release" in form.changed_data:
            action = ("withdraw" if obj.release is None else
                      "schedule" if obj.release > timezone.now() else "publish")
        Audit.objects.create(actor=request.user.pk, target=obj.pk,
                             action=f"{obj._meta.model_name}.{action}")

    def has_delete_permission(self, request, obj=None):
        return False


@admin.register(Series)
class SeriesAdmin(Editorial):
    list_display = ("id", "name")


@admin.register(Episode)
class EpisodeAdmin(Editorial):
    list_display = ("id", "series", "season", "number", "title", "release")
    # Display names in forms without putting them in audit representations.
    def formfield_for_foreignkey(self, db_field, request, **kwargs):
        field = super().formfield_for_foreignkey(db_field, request, **kwargs)
        field.label_from_instance = lambda series: f"{series.pk} · {series.name}"
        return field
