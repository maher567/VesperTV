// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';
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
