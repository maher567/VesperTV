// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';

import 'football_clip.dart';

const majorLeagues = {
  4328: ('الإنجليزي', 'Premier League'),
  4335: ('الإسباني', 'La Liga'),
  4332: ('الإيطالي', 'Serie A'),
  4331: ('الألماني', 'Bundesliga'),
  4334: ('الفرنسي', 'Ligue 1'),
};

/// The public day feed can be capped at two unrelated videos.
/// Resolve the latest played round, then include the previous round.
Future<List<FootballClip>> leagueHighlights(
  int league,
  Future<String> Function(String) get,
) async {
  if (!majorLeagues.containsKey(league)) throw ArgumentError.value(league);
  List events(String body) {
    final parsed = jsonDecode(body);
    if (parsed is! Map || !parsed.containsKey('events'))
      throw const FormatException();
    return (parsed['events'] ?? []) as List;
  }

  final recent = events(await get('eventspastleague.php?id=$league'));
  if (recent.isEmpty) return [];
  final last = recent.first as Map;
  final season = last['strSeason'];
  final round = int.tryParse('${last['intRound']}');
  if ('${last['idLeague']}' != '$league' ||
      season is! String ||
      !RegExp(r'^\d{4}-\d{4}$').hasMatch(season) ||
      round == null ||
      round < 1)
    throw const FormatException();
  final rows = <Map>[];
  for (final r in [round, if (round > 1) round - 1]) {
    try {
      final result = events(
        await get('eventsround.php?id=$league&r=$r&s=$season'),
      );
      rows.addAll(
        result.whereType<Map>().where(
          (e) => '${e['idLeague']}' == '$league' && e['strSeason'] == season,
        ),
      );
    } catch (_) {
      if (r == round ||
          !rows.any((e) => e['strVideo']?.toString().isNotEmpty == true))
        rethrow;
    }
  }
  rows.sort(
    (a, b) => '${b['dateEvent']} ${b['strTime']}'.compareTo(
      '${a['dateEvent']} ${a['strTime']}',
    ),
  );
  return FootballClip.parse(
    jsonEncode({
      'tvhighlights': [
        for (final e in rows)
          {...e, 'strLeague': "${e['strLeague']} · ${e['dateEvent']}"},
      ],
    }),
  );
}
