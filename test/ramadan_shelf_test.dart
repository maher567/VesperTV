// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';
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
}
