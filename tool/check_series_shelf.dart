// SPDX-License-Identifier: GPL-3.0-only
import '../lib/models/series_shelf.dart';
import '../lib/models/series_blurbs.dart';
import '../lib/models/series_credits.dart';
import '../lib/models/roya_catalog.dart';
import '../lib/models/shahid_catalog.dart';

void main() {
  final shows = LibrarySeries.all;
  if (shows.length != freeRoyaSeries.length + shahidSeries.length ||
      seriesCredits.keys.any((id) => !shows.containsKey(id)) ||
      shows.keys.any((id) => !seriesBlurbs.containsKey(id))) {
    throw StateError('Catalogue ID mismatch');
  }
  var history = <String>[];
  var count = 0;
  for (final t in shows.values) {
    for (final (i, id) in t.episodes.indexed) {
      history = rememberEpisode(history, t.id, id);
      final current = recentEpisodes(history).first;
      if (current != (t, i) ||
          history.length > 12 ||
          history.where((v) => v.startsWith('${t.id}:')).length != 1) {
        throw StateError('Incorrect selection ${t.name} $i');
      }
      count++;
    }
  }
  if (recentEpisodes(['bogus', '2015:999999', '0:0']).isNotEmpty ||
      seriesCredits[49923670247148]?.$1 != 2026 ||
      shows[980361]?.shahid?.season != 1 ||
      shows[1018546]?.shahid?.season != 2) {
    throw StateError('Invalid season or metadata');
  }
  print(
    'Verified ${shows.length} series/seasons, ${seriesCredits.length} credits and $count episode selections.',
  );
}
