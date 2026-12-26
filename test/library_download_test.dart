// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nox_iptv/models/free_catalog.dart';
import 'package:nox_iptv/screens/roya_library.dart';
import 'package:nox_iptv/services/storage_service.dart';
import 'package:nox_iptv/widgets/public_download_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('library download rejects page paths before choosing a location',
      (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold()));
    await downloadVideo(t.element(find.byType(Scaffold)),
        const ArchiveVideo('demo', '../page.mp4', 'demo'));
    await t.pumpAndSettle();
    expect(find.text('لا يتوفر ملف مباشر مصرّح بتنزيله.'), findsOneWidget);
  });

  testWidgets('library download saves the selected file without playing it',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final dir = Directory.systemTemp.createTempSync('library-download-');
    addTearDown(() => dir.deleteSync(recursive: true));
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dir.path);
    const title = FreeTitle(
        'تجربة', 'Demo', 2027, [ArchiveVideo('demo', 'demo.mp4', 'demo')]);
    final requests = <Uri>[];
    var plays = 0;
    final data = [0, 0, 0, 12, 102, 116, 121, 112, 0, 0, 0, 0];
    await http.runWithClient(() async {
      await t.pumpWidget(Provider.value(
          value: storage,
          child: MaterialApp(
              home: Scaffold(
                  body: Builder(
                      builder: (ctx) => TextButton(
                          onPressed: () => openArchiveEpisodes(
                                  ctx, title, title.ar, (_, i) async {
                                plays++;
                              }),
                          child: const Text('فتح')))))));
      await t.tap(find.text('فتح'));
      await t.pumpAndSettle();
      final button = find.byTooltip('تنزيل الحلقة');
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.runAsync(() async {
        await t.tap(button);
      });
      for (var i = 0;
          i < 100 && find.text('اكتمل التنزيل').evaluate().isEmpty;
          i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('اكتمل التنزيل'), findsOneWidget);
      expect(requests,
          [Uri.parse('https://archive.org/download/demo/demo.mp4?download=1')]);
      expect(
          File('${dir.path}/VesperDownloads/demo.mp4').readAsBytesSync(), data);
      expect(plays, 0);
      expect(storage.libraryShelf(saved: false), isEmpty);
      await t.tap(find.text('إغلاق'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.runAsync(() => Future<void>.delayed(Duration.zero));
      await t.pump();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byIcon(Icons.download_outlined), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
      // Allow the artwork cache cleanup timer to run after unmount.
      await t.pump(const Duration(seconds: 11));
    },
        () => MockClient((request) async {
              // The card may independently request its cached artwork.
              if (request.url.toString() == title.videos.single.cover) {
                return http.Response('', 404);
              }
              requests.add(request.url);
              return http.Response.bytes(data, 200,
                  headers: {'content-type': 'video/mp4'});
            }));
  });
}
