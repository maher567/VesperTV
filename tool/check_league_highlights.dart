// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';

import '../lib/models/league_highlights.dart';
import '../lib/models/viewer_quality.dart';

Future<void> main() async {
  for (final id in majorLeagues.keys) {
    final row = {
      'idLeague': '$id',
      'strSport': 'Soccer',
      'strLeague': majorLeagues[id]!.$2,
      'strEvent': 'Home vs Away',
      'strSeason': '2026-2027',
      'intRound': '8',
      'strVideo': 'https://youtu.be/TL_E--k9Bak',
    };
    final calls = <String>[];
    final items = await leagueHighlights(id, (path) async {
      calls.add(path);
      return jsonEncode({
        'events': [
          row,
          {...row, 'idLeague': '0', 'strVideo': 'https://youtu.be/J4334NsIoCs'},
        ],
      });
    });
    if (items.single.video != 'TL_E--k9Bak' ||
        calls.length != 3 ||
        !calls.last.endsWith('r=7&s=2026-2027'))
      throw StateError('$id: $calls');
  }
  if ((await leagueHighlights(4328, (_) async => '{"events":null}')).isNotEmpty)
    throw StateError('Empty league');
  for (final h in preferredHeights) {
    if (!playerViewport(h).contains('const limit=$h;'))
      throw StateError('Invalid height');
  }
  print(
    'Verified league selection, rounds, deduplication and quality settings.',
  );
}
