# SPDX-License-Identifier: GPL-3.0-only
from django.contrib import admin
from django.utils import timezone
from .models import Audit, Episode, LiveChannel, Series

admin.site.site_header = "تحرير رمضان · محلي"
admin.site.index_template = "desk_index.html"


class Editorial(admin.ModelAdmin):
    def save_model(self, request, obj, form, change):
        super().save_model(request, obj, form, change)
        action = "edit" if change else "create"
        if isinstance(obj, Episode) and "release" in form.changed_data:
            action = ("withdraw" if obj.release is None else
                      "schedule" if obj.release > timezone.now() else "publish")
        if isinstance(obj, LiveChannel) and "published" in form.changed_data:
            action = "publish" if obj.published else "withdraw"
        Audit.objects.create(actor=request.user.pk, target=obj.pk,
                             action=f"{obj._meta.model_name}.{action}")

    def has_delete_permission(self, request, obj=None):
        return False


@admin.register(Series)
class SeriesAdmin(Editorial):
    list_display = ("id", "name")


@admin.register(Episode)
class EpisodeAdmin(Editorial):
    list_display = ("id", "series", "season", "number", "title", "release", "availability")
    # Display names in forms without putting them in audit representations.
    def formfield_for_foreignkey(self, db_field, request, **kwargs):
        field = super().formfield_for_foreignkey(db_field, request, **kwargs)
        field.label_from_instance = lambda series: f"{series.pk} · {series.name}"
        return field


@admin.register(LiveChannel)
class LiveChannelAdmin(Editorial):
    list_display = ("id", "name", "group", "position", "published", "availability")
    list_filter = ("published", "group")
