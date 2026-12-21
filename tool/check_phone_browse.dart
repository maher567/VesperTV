// SPDX-License-Identifier: GPL-3.0-only
import '../lib/models/series_blurbs.dart';
import '../lib/models/shahid_catalog.dart';
import '../lib/models/roya_catalog.dart';
import '../lib/utils/maher_tab_order.dart';

void main() {
  for (final width in [320.0, 360.0, 390.0, 412.0, 430.0, 540.0]) {
    for (final size in [(width, 844.0), (844.0, width)]) {
      if (!phoneLayout(size.$1, size.$2, mobile: true))
        throw StateError('Phone layout missing for $size');
      if ((size.$1 - 36) / 2 < 140 ||
          (size.$1 - 24) / phoneDestinations.length < 48)
        throw StateError('Crowded $size');
    }
  }
  if (phoneLayout(1080, 540, mobile: false) ||
      phoneDestinations.contains('TV') ||
      phoneDestinations[2] != 'Home' ||
      !phoneDestinations.contains('sports') ||
      !phoneDestinations.contains('TV Shows'))
    throw StateError('Destinations');
  final keys = {
    ...freeRoyaSeries.map((s) => s.id),
    ...shahidSeries.map((s) => s.episodes.first.$1),
  };
  if (keys.length != seriesBlurbs.length ||
      keys.any((k) => (seriesBlurbs[k] ?? '').length < 20))
    throw StateError(
      'Missing plot: ${keys.difference(seriesBlurbs.keys.toSet())}',
    );
  print(
    'Verified 12 phone sizes, destinations and ${keys.length} Arabic catalogue blurbs.',
  );
}
