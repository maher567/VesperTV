// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/arabic_highlight.dart';

const broadcasters = {
  'beINSPORTS': 'beIN SPORTS',
  'thmanyahsports': 'ثمانية الرياضية',
  'ADsportsTV': 'أبوظبي الرياضية',
  'ONTimeSports': 'أون تايم سبورتس',
};

class ArabicHighlights {
  final client = http.Client();
  static final _channels = <String, String>{};
  static final _details = <String, ArabicHighlight?>{};
  static final _cache = <String, (DateTime, List<ArabicHighlight>)>{};
  Future<String> _get(Uri uri) async {
    final r = await client.get(uri).timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) throw const FormatException();
    return utf8.decode(r.bodyBytes, allowMalformed: true);
  }

  Future<List<ArabicHighlight>> _channel(String handle) async {
    var id = _channels[handle];
    if (id == null) {
      final page = await _get(Uri.https('www.youtube.com', '/@$handle'));
      id =
          RegExp(r'feeds/videos\.xml\?channel_id=(UC[\w-]{22})')
              .firstMatch(page)
              ?.group(1) ??
          RegExp(r'"externalId":"(UC[\w-]{22})"').firstMatch(page)?.group(1);
      if (id == null) throw const FormatException();
      _channels[handle] = id;
    }
    final xml = await _get(
      Uri.https('www.youtube.com', '/feeds/videos.xml', {'channel_id': id}),
    );
    return readChannel(xml, broadcasters[handle]!);
  }

  Future<List<ArabicHighlight>> _publisher() async {
    final ids = publisherIds(
      await _get(Uri.https('www.btolat.com', '/video/type/10/ملخص-المباريات')),
    );
    if (ids.isEmpty) throw const FormatException();
    final result = <ArabicHighlight>[];
    if (_details.length > 120) _details.clear();
    var index = 0, answered = 0;
    Future<void> worker() async {
      while (index < ids.length && index < 15) {
        final id = ids[index++];
        try {
          if (!_details.containsKey(id)) {
            final page = await _get(Uri.https('www.btolat.com', '/video/$id'));
            _details[id] = readPublisher(page, id);
          }
          answered++;
          if (_details[id] case final item?) result.add(item);
        } catch (_) {}
      }
    }

    await Future.wait(List.generate(3, (_) => worker()));
    if (answered == 0) throw const FormatException();
    return result;
  }

  Future<List<ArabicHighlight>> goals(String home, String away) async {
    final ids = fixtureGoals(
      await _get(Uri.https('www.btolat.com', '/videos')),
      home,
      away,
    );
    final rows = <ArabicHighlight>[];
    for (final id in ids.take(2)) {
      final item = readPublisher(
        await _get(Uri.https('www.btolat.com', '/video/$id')),
        id,
        allowGoals: true,
      );
      if (item != null && item.goals) rows.add(item);
    }
    return rows;
  }

  static bool _refreshing = false;
  static Future<void> refreshFinished() async {
    if (_refreshing) return;
    _refreshing = true;
    final service = ArabicHighlights();
    try {
      await Future.wait(
        [...broadcasters.keys, 'btolat', 'filgoal'].map((source) async {
          try {
            await service.fetch(source, fresh: true);
          } catch (_) {
            /* Retry on open. */
          }
        }),
      );
    } finally {
      service.client.close();
      _refreshing = false;
    }
  }

  List<ArabicHighlight> cached(String source) => _cache[source]?.$2 ?? const [];

  Future<List<ArabicHighlight>> fetch(String key, {bool fresh = false}) async {
    final previous = _cache[key];
    if (!fresh &&
        previous != null &&
        DateTime.now().difference(previous.$1).inMinutes < 10)
      return previous.$2;
    final list =
        await (key == 'filgoal'
                ? _get(Uri.https('www.filgoal.com', '/videos'))
                      .then(readFilGoal)
                : key == 'btolat'
                ? _publisher()
                : _channel(key))
            .timeout(const Duration(seconds: 24));
    // Keep recent clips when a busy matchday pushes them off the front page.
    final seen = <String>{};
    final recent = [
      ...list,
      ...?_cache[key]?.$2,
    ].where((c) => seen.add(c.youtube ?? c.page.toString())).take(120).toList();
    _cache[key] = (DateTime.now(), recent);
    return recent;
  }
}
