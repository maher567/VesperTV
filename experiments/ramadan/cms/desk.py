# SPDX-License-Identifier: GPL-3.0-only
from django.core.exceptions import PermissionDenied
from django.db.models import Count, Q
from django.shortcuts import render
from django.utils.timezone import now
from django.views.decorators.http import require_GET

from .models import Episode, LiveChannel, Series


@require_GET
def desk(request):
    # admin_view requires active staff. Check editorial scopes separately.
    if not request.user.has_perms(["cms.change_series", "cms.change_episode"]):
        raise PermissionDenied
    instant = now()
    states = {
        "published": ("منشور", Q(release__lte=instant)),
        "scheduled": ("مجدول", Q(release__gt=instant)),
        "draft": ("مسودة", Q(release__isnull=True)),
    }
    counts = Episode.objects.aggregate(**{
        key: Count("pk", filter=query) for key, (_, query) in states.items()
    })
    selected = request.GET.get("state", "")
    if selected not in states:
        selected = ""
    episodes = Episode.objects.select_related("series")
    if selected:
        episodes = episodes.filter(states[selected][1])
    series = Series.objects.annotate(visible=Count("episode", filter=Q(
        episode__in=Episode.visible().order_by()))).order_by("-pk")
    ordering = ("release", "pk") if selected == "scheduled" else ("-pk",)
    data = {
        "instant": instant, "selected": selected,
        "filters": [(key, label, counts[key]) for key, (label, _) in states.items()],
        "episodes": episodes.order_by(*ordering)[:8],
        "total": sum(counts.values()), "series": series[:6], "series_count": series.count(),
    }
    if request.user.has_perm("cms.change_livechannel"):
        channels = LiveChannel.objects.all()
        data.update(channels=channels[:6], channel_count=channels.count(),
                    published=channels.filter(published=True).count(), available=LiveChannel.visible().count())
    return render(request, "desk.html", data)
