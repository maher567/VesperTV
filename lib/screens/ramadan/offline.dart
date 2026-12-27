// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'connected.dart';
import 'schedule.dart';

/// In-memory adapter only. No IO client, credentials, streams or provider URLs.
class OfflineCatalog extends http.BaseClient {
  static const names = ['سرّ الميناء', 'ظل النخيل', 'ليالي القمر'];
  static const episodes = [
    ['المفتاح', 'المرفأ'],
    ['الوعد', 'المسافر'],
    ['الرسالة', 'اللقاء']
  ];
  static final base = Uri.parse('http://127.0.0.1:8765');
  final epoch = DateTime.now().toUtc();

  Map<String, Object> series(int i) =>
      {'id': 'r27-s${i + 1}', 'type': 'series', 'name': names[i]};

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final uri = request.url;
    if (request.method != 'GET' ||
        uri.origin != base.origin ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw StateError('Offline only');
    }
    http.StreamedResponse json(Object value) =>
        http.StreamedResponse(Stream.value(utf8.encode(jsonEncode(value))), 200,
            headers: {'content-type': 'application/json; charset=utf-8'});
    switch (uri.path) {
      case '/manifest.json':
        return json({
          'id': 'local.p2',
          'name': 'P2',
          'version': '1.0.0',
          'resources': ['catalog', 'meta'],
          'types': ['series'],
          'catalogs': [
            {'id': 'ramadan', 'type': 'series', 'name': 'رمضان'}
          ]
        });
      case '/catalog/series/ramadan.json':
        return json({'metas': List.generate(names.length, series)});
      case '/schedule.json':
        return json({
          'slots': [
            for (final (i, name) in names.indexed)
              for (final n in [1, 2, 3])
                {
                  'series': name,
                  'season': 1,
                  'episode': n,
                  'available': n <= 2,
                  'utc': epoch
                      .add(
                          Duration(hours: (n - 2) * 24 - i + (n == 3 ? 0 : -1)))
                      .toIso8601String()
                }
          ]
        });
    }
    for (final (i, titles) in episodes.indexed) {
      if (uri.path == '/meta/series/r27-s${i + 1}.json') {
        return json({
          'meta': {
            ...series(i),
            'videos': [
              for (final (j, title) in titles.indexed)
                {
                  'id': 'r27-e${i * 2 + j + 1}',
                  'season': 1,
                  'episode': j + 1,
                  'title': title
                }
            ]
          }
        });
      }
    }
    throw StateError('Unknown fixture');
  }
}

class OfflineShelf extends StatefulWidget {
  const OfflineShelf({super.key, required this.play, required this.busy});
  final Future<void> Function() play;
  final bool busy;
  @override
  State<OfflineShelf> createState() => _OfflineShelfState();
}

class _OfflineShelfState extends State<OfflineShelf> {
  final catalog = OfflineCatalog();
  bool schedule = false;
  @override
  void dispose() {
    catalog.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: ink,
      appBar: AppBar(
        backgroundColor: ink,
        title: const Text('معاينة رمضان · P2', style: TextStyle(fontSize: 17)),
        actions: [
          TextButton(
              onPressed: widget.busy
                  ? null
                  : () => setState(() => schedule = !schedule),
              child: Text(schedule ? 'العودة للفهرس' : 'جدول العرض',
                  style: const TextStyle(color: ivory)))
        ],
      ),
      body: SafeArea(
          child: Column(children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Text(
                widget.busy
                    ? 'جارٍ تحضير المقطع…'
                    : 'معاينة بلا اتصال · عناوين ومواعيد تجريبية',
                style: const TextStyle(color: muted))),
        Expanded(
            child: schedule
                ? ReleaseSchedule(client: catalog, base: OfflineCatalog.base)
                : ConnectedShelf(
                    client: catalog,
                    port: OfflineCatalog.base.port,
                    clipLabel:
                        'كل الحلقات تعرض المقطع التجريبي الصامت نفسه · ٢٠ ثانية',
                    play: (_, __) => widget.play())),
      ])));
}
