// SPDX-License-Identifier: GPL-3.0-only
import '../lib/models/shahid_catalog.dart';
import '../lib/models/shahid_playback.dart';

void main() {
  final arabji = shahidSeries.firstWhere(
    (s) => s.slug == 'العربجي' && s.season == 2,
  );
  if (!arabji.player(0).path.endsWith('/id-1018546') ||
      arabji.duration(0) != '40:46' ||
      royaAlternative(arabji, 0) != null ||
      !episodeSearch(
        arabji,
        0,
      ).queryParameters['search_query']!.contains('العربجي الجزء 2 الحلقة 1'))
    throw StateError('Wrong episode');
  final alternatives = {
    for (final s in shahidSeries)
      for (var i = 0; i < s.episodes.length; i++)
        if (royaAlternative(s, i) case final uri?) uri.toString(),
  };
  if (alternatives.length != 60 ||
      !alternatives.contains('https://roya.tv/videos/112016') ||
      !alternatives.contains('https://roya.tv/videos/108094'))
    throw StateError('Invalid alternate list ${alternatives.length}');
  print(
    'Verified Al Arabji S2E1 and ${alternatives.length} episode-specific alternatives.',
  );
}
