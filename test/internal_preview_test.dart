// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:nox_iptv/utils/alpha_build.dart';
import 'package:nox_iptv/screens/ramadan/offline.dart';
import '../experiments/ramadan/app_route_test.dart' show loadCaptureFonts;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_hdr/video_player_hdr.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nox_iptv/screens/public_video.dart';
import 'package:nox_iptv/screens/ramadan_preview.dart';

void main() {
  if (!const bool.fromEnvironment('VESPER_ALPHA')) {
    test('ordinary builds cannot open preview or developer login', () {
      expect(previewEnabled, isFalse);
      expect(cmsPreviewEnabled, isFalse);
      expect(() => previewRoute(), throwsStateError);
    });
  }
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

  if (kOfflineP2) {
    testWidgets('offline P2 catalog, schedule and isolated playback',
        (t) async {
      final dir = Platform.environment['PREVIEW_DIR'];
      await t.runAsync(() => loadCaptureFonts(dir));
      expect(
          kAndroidApplicationId, 'io.github.maher567.streampro.alpha.p2.debug');
      expect(cmsPreviewEnabled, isFalse);
      final client = OfflineCatalog();
      await expectLater(
          client.get(Uri.parse('https://example.invalid/manifest.json')),
          throwsStateError);
      await expectLater(
          client.get(OfflineCatalog.base.resolve('/stream/series/r27-e1.json')),
          throwsStateError);
      final temp = Directory.systemTemp.createTempSync('p2-');
      addTearDown(() => temp.deleteSync(recursive: true));
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => temp.path);
      final old = VideoPlayerPlatform.instance;
      VideoPlayerPlatform.instance = _Platform();
      addTearDown(() => VideoPlayerPlatform.instance = old);
      SharedPreferences.setMockInitialValues({'nox_last_channel_id': 'real'});
      final clips = <_Clip>[];
      final key = GlobalKey();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1280, 720);
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(
          key: key,
          child: OfflinePreviewApp(controllerForTest: (file) {
            final clip = _Clip(file, false);
            clips.add(clip);
            return clip;
          })));
      await t.pumpAndSettle();
      Future<void> capture(String name) async {
        if (dir == null) return;
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await t.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1.5);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('$dir/p2-$name.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      final first = find.byKey(const ValueKey('r27-s1'));
      expect(Directionality.of(t.element(first)), TextDirection.rtl);
      expect(find.text('دخول'), findsNothing);
      await t.tap(first);
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await t.pumpAndSettle();
      expect(find.text('المفتاح'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pumpAndSettle();
      expect(find.text('المسافر'), findsOneWidget);
      expect(find.text('المفتاح'), findsNothing);
      await capture('tv');
      t.view.physicalSize = const Size(390, 844);
      await t.pumpAndSettle();
      await capture('phone');
      await t.tap(find.text('جدول العرض'));
      await t.pumpAndSettle();
      expect(find.text('قادمة'), findsWidgets);
      expect(find.text('متاحة الآن'), findsWidgets);
      await capture('schedule');
      await t.tap(find.text('العودة للفهرس'));
      await t.pumpAndSettle();
      await t.tap(find.text('ليالي القمر'));
      await t.pumpAndSettle();
      final episode = find.text('الرسالة');
      await t.ensureVisible(episode);
      await t.pumpAndSettle();
      await t.tap(episode);
      await t.pumpAndSettle();
      expect(find.textContaining('٢٠ ثانية'), findsOneWidget);
      await t.tap(find.text('تشغيل داخل التطبيق'));
      await t.pumpAndSettle();
      for (var i = 0;
          i < 150 && find.byType(VideoPlayerHdr).evaluate().isEmpty;
          i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 50));
      }
      await t.pumpAndSettle();
      expect(find.byType(VideoPlayerHdr), findsOneWidget);
      expect(clips.single.bytes,
          File('assets/preview/harbor.mp4').readAsBytesSync());
      await t.pageBack();
      await t.pumpAndSettle();
      for (var i = 0; i < 100 && temp.listSync().isNotEmpty; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      expect(clips.single.closed, isTrue);
      expect(temp.listSync(), isEmpty);
      expect(episode, findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {'nox_last_channel_id'});
      expect(prefs.getString('nox_last_channel_id'), 'real');
    });
    return;
  }
  testWidgets(
      'preview isolates each tap pair through back, failure and completion',
      (tester) async {
    final dir = Directory.systemTemp.createTempSync('p1-');
    addTearDown(() => dir.deleteSync(recursive: true));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dir.path);
    final old = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = _Platform();
    addTearDown(() => VideoPlayerPlatform.instance = old);
    SharedPreferences.setMockInitialValues({'nox_last_channel_id': 'real'});
    final calls = <_Clip>[];
    await tester
        .pumpWidget(MaterialApp(home: RamadanPreview(controllerForTest: (file) {
      final player = _Clip(file, calls.length == 1);
      calls.add(player);
      return player;
    })));
    expect(find.text('سرّ الميناء'), findsOneWidget);
    final button = find.text('الحلقة ١ · المفتاح');
    expect(Directionality.of(tester.element(button)), TextDirection.rtl);
    final asset = File('assets/preview/harbor.mp4').readAsBytesSync();
    for (var attempt = 0; attempt < 4; attempt++) {
      await tester.runAsync(() async {
        await tester.tap(button);
        await tester.tap(button);
        for (var i = 0; i < 100 && calls.length <= attempt; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
      expect(calls, hasLength(attempt + 1));
      final player = calls.last;
      expect(player.bytes, asset);
      if (attempt == 1) {
        expect(find.text('تعذّر تشغيل فيديو المعاينة المحلي'), findsOneWidget);
      } else {
        expect(find.byType(VideoPlayerHdr), findsOneWidget);
        expect(player.file.existsSync(), isTrue);
        if (attempt == 0) {
          await tester.binding.handlePopRoute();
        } else if (attempt == 3) {
          player.value =
              player.value.copyWith(errorDescription: 'decode failed');
        } else {
          player.value = player.value.copyWith(isCompleted: true);
        }
        await tester.pumpAndSettle();
        if (attempt == 3) {
          expect(
              find.text('تعذّر تشغيل فيديو المعاينة المحلي'), findsOneWidget);
        }
      }
      // Deletion can be visible on disk before its Future completes.
      for (var i = 0; i < 100 && button.evaluate().isEmpty; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pumpAndSettle();
      }
      expect(player.closed, isTrue);
      expect(dir.listSync(), isEmpty);
      expect(button, findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {'nox_last_channel_id'});
      expect(prefs.getString('nox_last_channel_id'), 'real');
    }
  });
}

class _Platform extends VideoPlayerPlatform {
  @override
  Future<void> init() async {}
  @override
  Widget buildView(int id) => const SizedBox();
  @override
  Future<void> dispose(int id) async {}
}

class _Clip extends VideoPlayerHdrController {
  _Clip(this.file, this.fail)
      : bytes = file.readAsBytesSync(),
        super.file(file);
  final File file;
  final List<int> bytes;
  final bool fail;
  bool closed = false;
  @override
  Future<void> initialize(
      {VideoViewType viewType = VideoViewType.textureView}) async {
    if (fail) throw StateError('decoder');
    value = value.copyWith(isInitialized: true, size: const Size(640, 360));
  }

  @override
  Future<void> play() async => value = value.copyWith(isPlaying: true);
  @override
  Future<void> dispose() async {
    closed = true;
    await super.dispose();
  }

  @override
  int get textureId => 9;
}
