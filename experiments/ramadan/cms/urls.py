# SPDX-License-Identifier: GPL-3.0-only
from django.contrib import admin
from django.contrib.auth.views import LoginView, LogoutView
from django.http import HttpResponse, JsonResponse
from django.urls import path, re_path
from django.views.decorators.cache import never_cache
from adapter import MANIFEST, silence
from .art import edit_art
from .desk import desk
from .clip import CLIP, deliver
from .hls import deliver_hls
from .models import Audit, Episode, LiveChannel, Series, SeriesArt


def show(series):
    return dict(id=f"r27-s{series.pk}", type="series", name=series.name)


@never_cache
def hub(request, kind, pk=None, skip=0, asset=None, slot=None, rolling=False):
    if kind == "channel_hls":
        if request.META.get("HTTP_HOST") != f"127.0.0.1:{request.META['SERVER_PORT']}":
            return HttpResponse(status=400)
        if request.META.get("QUERY_STRING"):
            return HttpResponse(status=404)
    user = request.user
    head = request.method == "HEAD" and kind in ("media", "channel_media", "channel_hls") and CLIP is not None
    if (request.method != "GET" and not head) or not user.has_perm("cms.watch") or user.is_staff:
        Audit.objects.create(actor=user.pk, action="denied." + kind)
        return HttpResponse(status=403) if head else JsonResponse({"error": 403}, status=403)
    if kind in ("channels", "channel_source", "channel_media", "channel_hls"):
        if not user.has_perm("cms.watch_channels"):
            Audit.objects.create(actor=user.pk, action="denied." + kind)
            return HttpResponse(status=403)
        visible = LiveChannel.objects.filter(published=True)
        if kind == "channels":
            return JsonResponse({"channels": [
                dict(id=f"r27-c{row.pk}", name=row.name, group=row.group, position=row.position)
                for row in visible]})
        if CLIP is None or not visible.filter(pk=pk).exists():
            return HttpResponse(status=404)
        if kind == "channel_hls":
            return deliver_hls(request, asset, rolling=rolling)
        if kind == "channel_source":
            return JsonResponse({"kind": "synthetic-mp4", "path": f"/live/v1/r27-c{pk}.mp4"})
        return deliver(request)
    if kind == "schedule":
        return JsonResponse({"slots": Episode.schedule()})
    episodes = Episode.visible()
    if kind == "art":
        row = SeriesArt.objects.filter(series_id=pk, slot=slot,
            series_id__in=episodes.values("series_id")).first()
        if row is None:
            return HttpResponse(status=404)
        return HttpResponse(bytes(row.data), content_type="image/png" if slot == "cover" else "image/jpeg",
                            headers={"X-Content-Type-Options": "nosniff", "Content-Length": str(len(row.data))})
    if kind == "manifest":
        return JsonResponse(MANIFEST)
    if kind == "catalog":
        rows = Series.objects.filter(pk__in=episodes.values("series_id")).order_by("pk")
        return JsonResponse({"metas": [show(s) for s in rows[skip:skip+50]]})
    if kind == "meta":
        videos = list(episodes.filter(series_id=pk).select_related("series"))
        if videos:
            return JsonResponse({"meta": dict(show(videos[0].series), videos=[
                dict(id=f"r27-e{v.pk}", season=v.season, episode=v.number,
                     title=v.title, released=v.release.isoformat()) for v in videos])})
    elif episodes.filter(pk=pk).exists():
        if kind == "media":
            if CLIP is not None:
                return deliver(request)
            return HttpResponse(silence(), content_type="audio/wav")
        name = "فيديو اختبار صامت" if CLIP is not None else "صمت تجريبي"
        url = f"http://127.0.0.1:{request.META['SERVER_PORT']}/media/r27-e{pk}.{EXT}"
        return JsonResponse({"streams": [dict(name=name, url=url)]})
    return HttpResponse(status=404) if head else JsonResponse({"error": 404}, status=404)


EXT = "mp4" if CLIP is not None else "wav"
urlpatterns = [
    path("admin/desk/series/<int:pk>/art/", admin.site.admin_view(edit_art), name="edit_art"),
    re_path(r"^art/r27-s(?P<pk>[1-9][0-9]{0,17})/(?P<slot>cover|backdrop)\Z", hub, {"kind": "art"}),
    path("admin/desk/", admin.site.admin_view(desk), name="desk"),
    path("admin/", admin.site.urls),
    path("login/", LoginView.as_view(template_name="reader.html")),
    path("logout/", LogoutView.as_view(next_page="/login/")),
    re_path(r"^live/v1/r27-c(?P<pk>[1-9][0-9]{0,17})/window/"
            r"(?P<asset>index\.m3u8|(?:0|[1-9][0-9]{0,9})\.ts)\Z",
            hub, {"kind": "channel_hls", "rolling": True}),
    re_path(r"^live/v1/r27-c(?P<pk>[1-9][0-9]{0,17})/hls/(?P<asset>index\.m3u8|[01]\.ts)\Z",
            hub, {"kind": "channel_hls"}),
    path("live/v1/channels.json", hub, {"kind": "channels"}),
    path("live/v1/r27-c<int:pk>/source.json", hub, {"kind": "channel_source"}),
    path("live/v1/r27-c<int:pk>.mp4", hub, {"kind": "channel_media"}),
    path("schedule.json", hub, {"kind": "schedule"}),
    path("manifest.json", hub, {"kind": "manifest"}),
    path("catalog/series/ramadan.json", hub, {"kind": "catalog"}),
    path("catalog/series/ramadan/skip=<int:skip>.json", hub, {"kind": "catalog"}),
    path("meta/series/r27-s<int:pk>.json", hub, {"kind": "meta"}),
    path("stream/series/r27-e<int:pk>.json", hub, {"kind": "stream"}),
    path(f"media/r27-e<int:pk>.{EXT}", hub, {"kind": "media"}),
]
