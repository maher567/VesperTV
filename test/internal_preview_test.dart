// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/models/channel.dart';
import 'package:nox_iptv/screens/public_video.dart';
import 'package:nox_iptv/screens/ramadan_preview.dart';

void main() {
  testWidgets('publisher pages never receive a native callback',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final context = tester.element(find.byType(Scaffold));
    var calls = 0;
    for (final host in [
      'roya.tv',
      'shahid.mbc.net',
      'youtube.com',
      'archive.org.example.invalid'
    ]) {
      await openPublicVideo(
          context, 'demo', Uri.https(host, '/download/demo/a.mp4'),
          native: () async {
        calls++;
      });
    }
    expect(calls, 0);
    await openPublicVideo(
        context, 'demo', Uri.https('archive.org', '/download/demo/a.mp4'),
        native: () async {
      calls++;
    });
    expect(calls, 1);
  });

  testWidgets('preview episode hands bundled MP4 to internal playback once',
      (tester) async {
    final dir = Directory.systemTemp.createTempSync('p1-');
    addTearDown(() => dir.deleteSync(recursive: true));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dir.path);
    final calls = <Channel>[];
    await tester.pumpWidget(
        MaterialApp(home: RamadanPreview(open: (_, c) async => calls.add(c))));
    expect(find.text('سرّ الميناء'), findsOneWidget);
    final button = find.text('الحلقة ١ · المفتاح');
    expect(Directionality.of(tester.element(button)), TextDirection.rtl);
    await tester.runAsync(() async {
      await tester.tap(button);
      await tester.tap(button);
      for (var i = 0; i < 100 && calls.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    final c = calls.single;
    expect(c.isLive, isFalse);
    expect(c.transientPlayback, isFalse);
    expect(File(c.url).readAsBytesSync(),
        File('assets/preview/harbor.mp4').readAsBytesSync());
  }, skip: !File('assets/preview/harbor.mp4').existsSync());
}
