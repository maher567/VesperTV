// SPDX-License-Identifier: GPL-3.0-only
import '../lib/models/episode_details.dart';
import '../lib/models/free_catalog.dart';
import '../lib/models/roya_catalog.dart';
import '../lib/models/sports.dart';
import '../lib/models/viewer_quality.dart';

void main() {
  final duration = RegExp(r'^\d+:[0-5]\d$');
  final ids = freeRoyaSeries.expand((t) => t.episodes.keys).toList();
  if (freeRoyaSeries.any((t) => t.id == 2090) ||
      ids.length != 371 ||
      episodeDetails[112016]?.$1 != '47:57') {
    throw StateError('Check free title coverage');
  }
  for (final id in ids) {
    final info = episodeDetails[id];
    if (info == null ||
        !duration.hasMatch(info.$1) ||
        (info.$2 ?? 0) < 0 ||
        info.$3.contains('..'))
      throw StateError('Invalid episode $id');
  }
  final archive = freeSeries.expand((t) => t.videos);
  for (final video in archive) {
    if (!duration.hasMatch(archiveDurations[video.file] ?? '') ||
        Uri.parse(video.url).host != 'archive.org')
      throw StateError(video.file);
  }
  const expected = [
    'eng.1',
    'esp.1',
    'ita.1',
    'ger.1',
    'fra.1',
    'ksa.1',
    'usa.1',
  ];
  for (final (i, id) in expected.indexed) {
    if (kDefaultSportsLeagueIds[i] != id ||
        footballRank(id) != i ||
        sportsLeagueById(id)?.espnPath != 'soccer/$id')
      throw StateError(id);
  }
  for (final h in preferredHeights) {
    if (!bootstrapPlayer(h).contains('const limit=$h;'))
      throw StateError('Quality');
  }
  print(
    'Verified ${ids.length} free Roya and ${archive.length} archive episode records and seven priority leagues.',
  );
}
