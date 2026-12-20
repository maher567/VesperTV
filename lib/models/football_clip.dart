// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';

import 'trailer.dart';

class FootballClip {
  const FootballClip(this.title, this.league, this.video);
  final String title, league, video;

  bool matches(String home, String away) {
    String clean(String s) => s
        .toLowerCase()
        .replaceAll(RegExp(r'\b(afc|fc|cf)\b'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final teams = title.split(RegExp(r'\s+vs\.?\s+', caseSensitive: false));
    return teams.length == 2 &&
        clean(home).isNotEmpty &&
        clean(away).isNotEmpty &&
        clean(teams.first) == clean(home) &&
        clean(teams.last) == clean(away);
  }

  static List<FootballClip> parse(String body) {
    final data = jsonDecode(body);
    if (data is! Map || !data.containsKey('tvhighlights'))
      throw const FormatException();
    final rows = data['tvhighlights'] ?? [];
    final seen = <String>{};
    final clips = <FootballClip>[];
    for (final row in rows as List) {
      if (row is! Map || row['strSport'] != 'Soccer') continue;
      final name = row['strEvent'];
      final id = TrailerLinks.videoId(row['strVideo']);
      if (name is! String || name.trim().isEmpty || id == null || !seen.add(id))
        continue;
      clips.add(FootballClip(name, row['strLeague']?.toString() ?? '', id));
    }
    return clips;
  }
}
