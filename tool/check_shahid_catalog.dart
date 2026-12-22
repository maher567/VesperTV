// SPDX-License-Identifier: GPL-3.0-only
import '../lib/models/shahid_catalog.dart';

void main() {
  final ids = <int>{};
  for (final title in shahidSeries) {
    for (final (i, episode) in title.episodes.indexed) {
      final embed = title.player(i);
      if (!ids.add(episode.$1) ||
          episode.$2 <= 0 ||
          embed.origin != 'https://shahid.mbc.net' ||
          !embed.path.startsWith('/ar/embed/player/episodes/') ||
          !embed.path.endsWith('/id-${episode.$1}') ||
          Uri.parse(title.image(i)).host != 'mbcshahid.net' ||
          title.player(i, embed: false).path.contains('/embed/'))
        throw StateError('${title.name} ${i + 1}');
    }
  }
  final arabji = shahidSeries.where((s) => s.slug == 'العربجي');
  if (ids.length != 908 ||
      arabji.length != 2 ||
      arabji.any((s) => s.episodes.length != 30) ||
      arabji.first.episodes.first.$1 != 980361 ||
      arabji.last.episodes.first.$1 != 1018546)
    throw StateError('Series coverage');
  print(
    'Verified ${ids.length} Shahid records in ${shahidSeries.length} seasons.',
  );
}
