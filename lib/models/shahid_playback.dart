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
