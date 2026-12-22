// SPDX-License-Identifier: GPL-3.0-only
import 'shahid_catalog.dart';
import 'roya_catalog.dart';

// Inspect rendered text only. The page source contains a dictionary of
// messages including the VPN error even when playback succeeds.
const shahidProbe = r'''
(() => {
  if (location.hostname !== 'shahid.mbc.net') return 'other';
  const video = [...document.querySelectorAll('video')].find(
    v => !v.paused && v.readyState >= 2 && v.currentTime > 0);
  if (video) return 'playing';
  const text = (document.body?.innerText || '').replace(/\s+/g,' ');
  if (/using (?:a )?VPN or proxy services|010203|استخدام (?:خاصية )?VPN|تستخدم (?:خدمة )?VPN/i.test(text)) return 'network';
  if (/not available in your (region|country)|غير مت[او]ح في (بلدك|منطقتك|دولتك)/i.test(text)) return 'region';
  if (/server error|error (?:on|connecting to) the server|service unavailable|bad gateway|gateway timeout|خطأ (?:في |من )?(?:السيرفر|الخادم)|تعذر الاتصال (?:بالخادم|بالسيرفر)|الخدمة غير متاحة مؤقت/i.test(text.replace(/[\u064b-\u0652]/g,''))) return 'server';
  if ([...document.querySelectorAll('video')].some(v=>v.error && v.clientWidth>0)) return 'media';
  return 'waiting';
})()
''';

Uri? royaAlternative(ShahidSeries series, int index) {
  if (series.season != 1 || index < 0 || index >= series.episodes.length)
    return null;
  final program = switch (series.slug) {
    'نسمات-أيلول' => 2015,
    'السبع' => 1714,
    _ => null,
  };
  if (program == null) return null;
  final other = freeRoyaSeries.firstWhere((s) => s.id == program);
  if (other.episodes.length != series.episodes.length) return null;
  return royaVideo(other.episodes.keys.elementAt(index));
}

Uri episodeSearch(
  ShahidSeries series,
  int index,
) => Uri.https('www.youtube.com', '/results', {
  'search_query':
      'مسلسل ${series.slug.replaceAll("-", " ")} الجزء ${series.season} الحلقة ${index + 1} كاملة القناة الرسمية',
});

// Only classify the current episode's stream request, never ads or artwork.
String? streamFailure(Uri url, int episode, int? status) {
  if (!url.host.endsWith('.shahid.net') ||
      !url.path.endsWith('/playout/v2/stream/$episode'))
    return null;
  if (status == 403) return 'denied';
  if (status != null && status >= 500 && status < 600) return 'server';
  return null;
}
