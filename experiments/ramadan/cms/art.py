# SPDX-License-Identifier: GPL-3.0-only
from io import BytesIO

from django.core.exceptions import PermissionDenied
from django.db import transaction
from django.http import HttpResponse
from django.shortcuts import get_object_or_404, render
from django.views.decorators.http import require_http_methods

from .models import Audit, Series, SeriesArt

LIMIT = 1024 * 1024


def clean(raw, slot, mime):
    from PIL import Image
    from .patterns import SAMPLES, sample
    _, expected, fmt, size = SAMPLES[slot]
    signature = b"\x89PNG\r\n\x1a\n" if fmt == "PNG" else b"\xff\xd8\xff"
    if mime != expected or not raw.startswith(signature) or raw != sample(slot):
        raise ValueError
    # Decode only a byte-exact local fixture. Re-encode pixels without metadata.
    with Image.open(BytesIO(raw), formats=[fmt]) as image:
        if image.size != size or image.mode != "RGB" or image.format != fmt:
            raise ValueError
        image.load()
        image.info.clear()
        out = BytesIO()
        image.save(out, fmt, quality=90)
        if out.tell() > LIMIT:
            raise ValueError
        return out.getvalue()


@require_http_methods(["GET", "POST"])
def edit_art(request, pk):
    if not request.user.has_perm("cms.change_series"):
        raise PermissionDenied
    series = get_object_or_404(Series, pk=pk)
    if request.method == "GET":
        return render(request, "art.html", {
            "series": series, "slots": list(series.seriesart_set.values_list("slot", flat=True))
        })
    from .patterns import LICENSE, SOURCE, SAMPLES
    slot = request.headers.get("X-Art-Slot")
    if (slot not in SAMPLES or request.GET or
            request.headers.get("X-Art-Name") != SAMPLES[slot][0] or
            request.headers.get("X-Art-Source") != SOURCE or
            request.headers.get("X-Art-License") != LICENSE):
        return HttpResponse(status=400)
    if not 0 < int(request.META.get("CONTENT_LENGTH") or 0) <= LIMIT:
        return HttpResponse(status=413)
    try:
        data = clean(request.body, slot, request.content_type)
    except (ValueError, OSError):
        return HttpResponse(status=400)
    with transaction.atomic():
        SeriesArt.objects.update_or_create(series=series, slot=slot, defaults={
            "data": data, "source": SOURCE, "license_code": LICENSE})
        Audit.objects.create(actor=request.user.pk, target=pk, action="series.art." + slot)
    return HttpResponse(status=204)
