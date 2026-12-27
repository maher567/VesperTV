// SPDX-License-Identifier: GPL-3.0-only
// Windows target semantics in flutter_tester. Never launch the native runner.
import 'dart:io';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/screens/ramadan/offline.dart';
import 'package:nox_iptv/screens/ramadan_preview.dart';
import 'package:nox_iptv/utils/alpha_build.dart';
import 'package:nox_iptv/utils/desktop_platform.dart';

void main() {
  testWidgets('Windows P2 flags cannot activate the Android preview route',
      (tester) async {
    expect(defaultTargetPlatform, TargetPlatform.windows);
    expect(usesMediaKitTarget, isTrue);
    expect(previewEnabled, isFalse);
    expect(cmsPreviewEnabled, isFalse);
    expect(() => previewRoute(), throwsStateError);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  if (!kOfflineP2) return;
  testWidgets('Windows target offline shelf to bundled clip boundary',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.reset);
    const asset = 'assets/preview/harbor.mp4';
    final source = File(asset).readAsBytesSync();
    expect(source.length, greaterThan(12));
    expect(String.fromCharCodes(source, 4, 8), 'ftyp');
    var selections = 0;
    ByteData? clip;
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: OfflineShelf(
          busy: false,
          play: () async {
            selections++;
            clip = await rootBundle.load(asset);
          }),
    ));
    await tester.pumpAndSettle();
    expect(find.text('معاينة رمضان · P2'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('جدول العرض'));
    await tester.pumpAndSettle();
    expect(find.text('قادمة'), findsWidgets);
    expect(find.text('متاحة الآن'), findsWidgets);
    await tester.tap(find.text('العودة للفهرس'));
    await tester.pumpAndSettle();
    final first = find.byKey(const ValueKey('r27-s1'));
    expect(Directionality.of(tester.element(first)), TextDirection.rtl);
    await tester.tap(first);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(find.text('المفتاح'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    final episode = find.text('المسافر');
    await tester.ensureVisible(episode);
    await tester.pumpAndSettle();
    await tester.tap(episode);
    await tester.pumpAndSettle();
    expect(selections, 0);
    await tester.tap(find.text('تشغيل داخل التطبيق'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 100 && clip == null; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(selections, 1);
    final data = clip!;
    expect(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        equals(source));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
