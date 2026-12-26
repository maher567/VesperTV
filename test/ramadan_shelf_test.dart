// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nox_iptv/screens/ramadan/connected.dart';

void main() {
  testWidgets('catalog waits, shows Arabic error and allows another request',
      (t) async {
    var calls = 0;
    final response = Completer<http.Response>();
    final client = MockClient((request) async {
      expect(request.url.host, '127.0.0.1');
      calls++;
      return response.future;
    });
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Directionality(
                textDirection: TextDirection.rtl,
                child: ConnectedShelf(port: 8765, client: client)))));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    response.complete(http.Response('', 503));
    await t.pumpAndSettle();
    expect(find.textContaining('تعذّر تحميل الفهرس'), findsOneWidget);
    expect(find.textContaining('لا توجد حلقات'), findsNothing);
    final before = calls;
    await t.tap(find.text('تحديث'));
    await t.pumpAndSettle();
    expect(calls, greaterThan(before));
  });
  testWidgets(
      'paging retries the same offset, deduplicates and ignores a late page',
      (t) async {
    final delayed = Completer<http.Response>();
    var calls = 0;
    Map<String, String> row(int i) =>
        {'type': 'series', 'id': 'r27-s$i', 'name': 'Show $i'};
    http.Response json(Object data) => http.Response(jsonEncode(data), 200,
        headers: {'content-type': 'application/json'});
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/manifest.json') {
        return json({
          'id': 'local.r27',
          'name': 'Demo',
          'version': '1.0.0',
          'resources': ['catalog', 'meta', 'stream'],
          'types': ['series'],
          'catalogs': [
            {'id': 'ramadan', 'type': 'series', 'name': 'Demo'}
          ]
        });
      }
      if (path == '/catalog/series/ramadan.json') {
        return json({'metas': List.generate(50, (i) => row(i + 1))});
      }
      if (path == '/meta/series/r27-s1.json') return json({'meta': row(1)});
      expect(path, '/catalog/series/ramadan/skip=50.json');
      calls++;
      if (calls == 1) return http.Response('', 503);
      if (calls == 2) {
        return json({
          'metas': [row(50), row(51), row(51)]
        });
      }
      return delayed.future;
    });
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Directionality(
                textDirection: TextDirection.rtl,
                child: ConnectedShelf(port: 8765, client: client)))));
    await t.pumpAndSettle();
    final more = find.byKey(const ValueKey('more'));
    final refresh = find.byKey(const ValueKey('reload'));
    final last = find.byKey(const ValueKey('r27-s51'));
    Future<void> tap(Finder target) async {
      await t.ensureVisible(target);
      await t.pump();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    expect(calls, 0);
    await tap(more);
    expect(find.textContaining('إعادة المحاولة'), findsOneWidget);
    await tap(more);
    expect(last, findsOneWidget);
    expect(find.byKey(const ValueKey('r27-s50')), findsOneWidget);
    expect(more, findsNothing);
    await tap(refresh);
    await t.ensureVisible(more);
    await t.pump();
    await t.tap(more);
    await t.tap(more);
    await t.pump();
    expect(calls, 3);
    await tap(refresh);
    delayed.complete(json({
      'metas': [row(51)]
    }));
    await t.pumpAndSettle();
    expect(last, findsNothing);
    expect(more, findsOneWidget);
  });
}
