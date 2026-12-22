// SPDX-License-Identifier: GPL-3.0-only
import '../lib/models/shahid_catalog.dart';
import '../lib/models/shahid_playback.dart';

void main() {
  final molana = shahidSeries.firstWhere((s) => s.slug == 'مولانا');
  const id = 49923670247148;
  final stream = Uri.parse(
    'https://api3.shahid.net/proxy/v2.1/playout/v2/stream/$id',
  );
  if (molana.episodes.first.$1 != id ||
      molana.player(0, embed: false).path.contains('/embed/') ||
      streamFailure(stream, id, 403) != 'denied' ||
      streamFailure(stream, id, 503) != 'server' ||
      streamFailure(stream, id, 401) != null ||
      streamFailure(stream, id + 1, 403) != null ||
      streamFailure(stream.replace(host: 'ads.example.com'), id, 503) != null ||
      royaAlternative(molana, 0) != null)
    throw StateError('Molana S1E1');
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
