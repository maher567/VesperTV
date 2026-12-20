// SPDX-License-Identifier: GPL-3.0-only
import '../lib/models/roya_catalog.dart';

void main() {
  final ids = <int>{};
  for (final t in [...royaSeries, ...royaMovies]) {
    if (t.episodes.isEmpty ||
        t.program.host != 'roya.tv' ||
        !t.cover.startsWith('https://img.roya.tv/')) {
      throw StateError(t.name);
    }
    for (final e in t.episodes.entries) {
      if (!ids.add(e.key) ||
          e.value.trim().isEmpty ||
          royaVideo(e.key).toString() != 'https://roya.tv/videos/${e.key}') {
        throw StateError(e.toString());
      }
    }
  }
  if (ids.length != 405 ||
      royaHighlights.length != 7 ||
      royaHighlights.keys.any(ids.contains)) {
    throw StateError('Check title and highlight coverage');
  }
  print(
    'Verified ${ids.length} episode and film pages plus ${royaHighlights.length} highlights.',
  );
}
