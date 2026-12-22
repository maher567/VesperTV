// SPDX-License-Identifier: GPL-3.0-only
import 'roya_catalog.dart';
import 'shahid_catalog.dart';

class LibrarySeries {
  LibrarySeries.roya(RoyaTitle t)
    : roya = t,
      shahid = null,
      id = t.id,
      name = t.name,
      cover = t.cover,
      episodes = t.episodes.keys.toList();
  LibrarySeries.shahid(ShahidSeries t)
    : shahid = t,
      roya = null,
      id = t.episodes.first.$1,
      name = t.name,
      cover = t.image(0),
      episodes = [for (final e in t.episodes) e.$1];

  final RoyaTitle? roya;
  final ShahidSeries? shahid;
  final int id;
  final String name, cover;
  final List<int> episodes;

  static final all = {
    for (final t in freeRoyaSeries) t.id: LibrarySeries.roya(t),
    for (final t in shahidSeries) t.episodes.first.$1: LibrarySeries.shahid(t),
  };
}

// Use provider episode IDs so a reordered catalogue cannot open another episode.
List<String> rememberEpisode(List<String> previous, int series, int episode) =>
    [
      '$series:$episode',
      ...previous.where((v) => !v.startsWith('$series:')).take(11),
    ];

Iterable<(LibrarySeries, int)> recentEpisodes(List<String> values) sync* {
  for (final value in values) {
    final parts = value.split(':');
    if (parts.length != 2) continue;
    final series = LibrarySeries.all[int.tryParse(parts.first)];
    final episode = int.tryParse(parts.last);
    if (series == null || episode == null) continue;
    final index = series.episodes.indexOf(episode);
    if (index >= 0) yield (series, index);
  }
}
