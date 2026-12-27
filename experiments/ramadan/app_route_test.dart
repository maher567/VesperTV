// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:video_player_hdr/video_player_hdr.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'package:nox_iptv/screens/ramadan_preview.dart';
import 'package:nox_iptv/screens/ramadan/reader.dart' as preview;

// ReaderSession is pinned to the disposable server.
class _LocalBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get overrideHttpClient => false;
}

void main() {
  _LocalBinding();
  final expiry = Platform.environment['R27_TEST_EXPIRY'] == '1';
  final dir = Platform.environment['PREVIEW_DIR'];
  setUpAll(() => loadCaptureFonts(dir));

  late Process server;
  late StreamIterator<String> lines;
  Future<String> next() async {
    if (!await lines.moveNext().timeout(const Duration(seconds: 15))) {
      throw StateError('fixture exited');
    }
    return lines.current;
  }

  final random = Random.secure();
  final password =
      base64Url.encode(List.generate(24, (_) => random.nextInt(256)));
  late int port;

  setUp(() async {
    server = await Process.start('python3', [
      '-B',
      'experiments/ramadan/reader_scenario.py',
      if (expiry) '--expiry',
      if (Platform.environment['R27_TEST_WINDOW'] == '1') '--window',
      if (Platform.environment['R27_TEST_SCHEDULE'] == '1') '--schedule',
      if (Platform.environment['R27_TEST_POSTGRES'] == '1') '--postgres'
    ], environment: {
      'R27_VIDEO': '1',
      'R27_HLS': '1',
      'R27_LARGE_CLIP': '1',
    });
    server.stderr.transform(utf8.decoder).listen(stderr.write);
    lines = StreamIterator(
        server.stdout.transform(utf8.decoder).transform(const LineSplitter()));
    server.stdin.writeln(password);
    await server.stdin.flush();
    port = int.parse(await next());
  });
  tearDown(() async {
    server.stdin.writeln("stop");
    await server.stdin.flush();
    expect(await server.exitCode, 0);
    await lines.cancel();
  });
  test('CSRF enforced and cookie never sent to a second origin', () async {
    final io = HttpClient()..findProxy = (_) => 'DIRECT';
    addTearDown(() => io.close(force: true));
    final login = Uri.parse('http://127.0.0.1:$port/login/');
    final page = await (await io.getUrl(login)).close();
    final csrf = page.cookies.singleWhere((c) => c.name == 'r27csrf');
    await page.drain<void>();
    final invalid = await io.postUrl(login);
    invalid.cookies.add(csrf);
    invalid.headers.contentType =
        ContentType('application', 'x-www-form-urlencoded');
    final body =
        Uri(queryParameters: {'username': 'reader', 'password': password})
            .query;
    invalid.contentLength = body.length;
    invalid.add(body.codeUnits);
    final rejected = await invalid.close();
    expect(rejected.statusCode, 403);
    await rejected.drain<void>();

    final source = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final sink = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() async {
      await source.close(force: true);
      await sink.close(force: true);
    });
    final other = Uri.parse('http://127.0.0.1:${sink.port}/manifest.json');
    var hits = 0;
    var sent = false;
    sink.listen((req) {
      hits++;
      req.response.close();
    });
    source.listen((req) async {
      await req.drain<void>();
      final res = req.response;
      if (req.method == 'POST') {
        res.cookies.add(Cookie('r27session', password)..path = '/');
        res.statusCode = 302;
        res.headers.set('location', '/manifest.json');
      } else if (req.uri.path == '/login/') {
        res.cookies.add(Cookie('r27csrf', password)..path = '/');
      } else {
        sent = req.cookies.any((c) => c.name == 'r27session');
        res.statusCode = 302;
        res.headers.set('location', other.toString());
      }
      await res.close();
    });
    final session = preview.ReaderSession(source.port, () {});
    addTearDown(session.close);
    await session.login(password);
    await expectLater(session.get(other), throwsStateError);
    await expectLater(
        session.get(Uri.parse('https://example.invalid/')), throwsStateError);
    await expectLater(
        session.get(session.base.resolve('/manifest.json')), throwsStateError);
    final images = preview.ReaderSession(source.port, () {});
    addTearDown(images.close);
    await images.login(password);
    await expectLater(images.art.decode('r27-s1', true, 64), throwsStateError);
    expect(images.closed, isTrue);
    final window = preview.ReaderSession(source.port, () {});
    addTearDown(window.close);
    await window.login(password);
    await expectLater(window.probe('r27-c1').poll(), throwsStateError);
    expect(window.closed, isTrue);
    expect(sent, isTrue);
    expect(hits, 0);
  });

  Future<void> journey(WidgetTester t,
      {bool pages = false,
      bool schedule = false,
      bool hls = false,
      bool staleChannel = false,
      bool channels = false}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1280, 720);
    addTearDown(t.view.reset);
    if (expiry) {
      // Flutter widget test under experiments/ rather than the test/ directory.
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues(
          {'nox_last_channel_id': 'sentinel'});
      final prefs = await SharedPreferences.getInstance();
      final external = <String>[];
      for (final name in [
        'plugins.flutter.io/url_launcher',
        'flutter/platform_views'
      ]) {
        t.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(MethodChannel(name), (call) async {
          external.add(call.method);
          return null;
        });
      }
      addTearDown(() {
        expect(prefs.getKeys(), {'nox_last_channel_id'});
        expect(prefs.getString('nox_last_channel_id'), 'sentinel');
        expect(external, isEmpty);
      });
    }
    final files = <File>[];
    var valid = false;
    Future<void> phase(String action) async {
      final ack = await t.runAsync(() async {
        server.stdin.writeln(action);
        await server.stdin.flush();
        return next();
      });
      expect(ack, action);
    }

    Future<void> settle() async {
      await t.pumpAndSettle(const Duration(milliseconds: 50),
          EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2));
    }

    Future<void> finish() async {
      await t.pump();
      for (var n = 0;
          n < 500 &&
              find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
          n++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)));
        await t.pump();
      }
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await settle();
    }

    Future<void> play([String title = 'المفتاح']) async {
      final card = find.textContaining(title);
      await t.ensureVisible(card);
      await settle();
      await t.tap(card);
      await settle();
      await t.tap(find.text('تشغيل داخل التطبيق'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
    }

    final temp = Directory.systemTemp.createTempSync('cms-preview-');
    addTearDown(() => temp.deleteSync(recursive: true));
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => temp.path);
    final old = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = _Platform();
    addTearDown(() => VideoPlayerPlatform.instance = old);
    final key = GlobalKey();
    await t.pumpWidget(MaterialApp(
        theme: ThemeData.dark().copyWith(
            textTheme: ThemeData.dark().textTheme.apply(
                fontFamily: dir == null ? null : 'Arabic',
                fontFamilyFallback: dir == null ? null : const ['Latin'])),
        builder: (_, child) => RepaintBoundary(key: key, child: child),
        home: Builder(
            builder: (ctx) => Scaffold(
                body: TextButton(
                    onPressed: () => Navigator.of(ctx).push(previewRoute(
                        port: port,
                        controllerForTest: (file) {
                          files.add(file);
                          valid = file.isAbsolute &&
                              file.parent.parent.path == temp.path &&
                              (hls
                                  ? validPlaylist(file)
                                  : file.lengthSync() > 1024 * 1024 &&
                                      String.fromCharCodes(
                                              header(file), 4, 8) ==
                                          'ftyp');
                          return _Clip(file, false);
                        })),
                    child: const Text('معاينة'))))));
    await t.tap(find.text('معاينة'));
    await settle();
    expect(find.text('الحلقة ١ · المفتاح'), findsOneWidget);
    await t.tap(find.text('فهرس المطوّر المحلي'));
    await settle();
    await t.enterText(find.byType(TextField), password);
    await t.tap(find.text('دخول'));
    await finish();
    final empty = find.text('لا توجد حلقات متاحة حاليًا');
    expect(empty, findsOneWidget);
    Future<void> refresh() async {
      await t.tap(find.text('تحديث'));
      await finish();
    }

    Future<void> checkPlayer() async {
      for (var i = 0;
          i < 150 && find.byType(VideoPlayerHdr).evaluate().isEmpty;
          i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 50));
      }
      await settle();
      expect(find.byType(VideoPlayerHdr), findsOneWidget);
      expect(valid, isTrue);
      expect(files.single.existsSync(), isTrue);
      await t.pageBack();
      // Advance the reverse transition before waiting for route.completed.
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await finish();
      expect(temp.listSync(), isEmpty);
    }

    Future<void> waitFor(Finder target) async {
      for (var n = 0; n < 200 && target.evaluate().isEmpty; n++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      expect(target, findsOneWidget);
    }

    Future<void> reenter() async {
      await phase('beforeLogout');
      await t.tap(find.text('خروج'));
      await waitFor(find.byType(TextField));
      await phase('afterLogout');
      await t.enterText(find.byType(TextField), password);
      await t.tap(find.text('دخول'));
      await finish();
      expect(empty, findsOneWidget);
    }

    if (channels) {
      await phase('channels');
      await t.tap(find.text('القنوات'));
      await finish();
      final first = find.text('قمر');
      final second = find.text('شروق');
      expect(Directionality.of(t.element(first)), TextDirection.rtl);
      expect(t.getTopLeft(first).dy, lessThan(t.getTopLeft(second).dy));
      expect(find.text('مسودة مخفية'), findsNothing);
      expect(find.text('سرية'), findsNothing);
      if (expiry) {
        await phase('lastTick');
        await t.tap(second);
        await checkPlayer();
        if (staleChannel) {
          await phase('expiry');
          await t.tap(first);
          await finish();
          expect(find.textContaining('تعذّر تشغيل القناة'), findsOneWidget);
          expect(first, findsNothing);
          expect(second, findsNothing);
          expect(find.byType(VideoPlayerHdr), findsNothing);
          expect(files, hasLength(1));
          expect(temp.listSync(), isEmpty);
          return;
        }
        await t.tap(find.textContaining('بث متجدد تجريبي'));
        await settle();
        await t.tap(first);
        await waitFor(find.textContaining('قمر · وصل المقطع 2'));
        await phase('expiry');
        await t.pump(const Duration(seconds: 2));
        await waitFor(find.textContaining('توقّف الفحص'));
        await finish();
        expect(first, findsNothing);
        expect(second, findsNothing);
        expect(find.textContaining('وصل المقطع'), findsNothing);
        await phase('expired');
        await reenter();
        await t.tap(find.text('القنوات'));
        await finish();
        expect(find.text('لا توجد قنوات منشورة'), findsOneWidget);
        expect(files, hasLength(1));
        expect(temp.listSync(), isEmpty);
        return;
      }
      if (Platform.environment['R27_TEST_WINDOW'] == '1') {
        Future<void> waitText(String text) async {
          final target = find.textContaining(text);
          for (var i = 0; i < 200 && target.evaluate().isEmpty; i++) {
            await t.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 20)));
            await t.pump();
          }
          expect(target, findsOneWidget);
        }

        final mode = find.textContaining('بث متجدد تجريبي');
        await t.tap(mode);
        await settle();
        await t.tap(first);
        await waitText('قمر · وصل المقطع 2');
        await phase('advance');
        await t.pump(const Duration(seconds: 2));
        await waitText('قمر · وصل المقطع 3');
        await phase('withdrawChannel');
        await t.pump(const Duration(seconds: 2));
        await waitText('توقّف الفحص');
        expect(find.textContaining('وصل المقطع'), findsNothing);
        await t.tap(second);
        await waitText('شروق · وصل المقطع 3');
        await t.tap(find.text('إيقاف الفحص'));
        await t.pump(const Duration(seconds: 3));
        expect(find.textContaining('وصل المقطع'), findsNothing);
        await t.tap(second);
        await waitText('شروق · وصل المقطع 3');
        await phase('beforeLogout');
        await t.tap(find.text('خروج'));
        await waitText('دخول القارئ');
        await phase('afterLogout');
        await t.enterText(find.byType(TextField), password);
        await t.tap(find.text('دخول'));
        await finish();
        await t.tap(find.text('القنوات'));
        await finish();
        expect(first, findsNothing);
        await t.tap(mode);
        await settle();
        await t.tap(second);
        await waitText('شروق · وصل المقطع 3');
        await phase('revokeChannels');
        await t.pump(const Duration(seconds: 2));
        await waitText('انتهت الجلسة أو سُحبت الصلاحية');
        expect(find.textContaining('وصل المقطع'), findsNothing);
        expect(files, isEmpty);
        return;
      }
      await t.tap(find.widgetWithText(ChoiceChip, 'طبيعة'));
      await settle();
      expect(first, findsNothing);
      await t.tap(find.widgetWithText(ChoiceChip, 'الكل'));
      await settle();
      if (hls) {
        await t.tap(find.text('تجربة HLS'));
        await settle();
      }
      await t.tap(second);
      await checkPlayer();
      expect(
          Focus.of(t.element(find.byKey(const ValueKey('r27-c1'))))
              .hasPrimaryFocus,
          isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await settle();
      expect(
          Focus.of(t.element(find.byKey(const ValueKey('r27-c2'))))
              .hasPrimaryFocus,
          isTrue);
      expect(files, hasLength(1));
      await phase('withdrawChannel');
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await finish();
      expect(find.textContaining('تعذّر تشغيل القناة'), findsOneWidget);
      expect(first, findsNothing);
      expect(second, findsOneWidget);
      expect(files, hasLength(1));
      await phase('revokeChannels');
      await t.tap(find.text('تحديث القنوات'));
      await finish();
      expect(second, findsNothing);
      expect(find.text('انتهت الجلسة أو سُحبت الصلاحية'), findsOneWidget);
      expect(temp.listSync(), isEmpty);
      return;
    }
    if (expiry) {
      await phase('announce');
      await t.tap(find.text('جدول العرض'));
      await finish();
      expect(find.textContaining('عرض قادم'), findsOneWidget);
      expect(find.textContaining('سر الميناء'), findsNothing);
      expect(find.textContaining('المفتاح'), findsNothing);
      expect(files, isEmpty);
      await phase('due');
      await phase('art');
      await phase('lastTick');
      await t.tap(find.text('العودة للفهرس'));
      await finish();
      final cover = find.byKey(const ValueKey('art-r27-s1-true'));
      final backdrop = find.byKey(const ValueKey('art-r27-s1-false'));
      await waitFor(cover);
      await waitFor(backdrop);
      await play();
      await checkPlayer();
      await t.tap(find.text('جدول العرض'));
      await finish();
      await phase('holdArt');
      await t.tap(find.text('العودة للفهرس'));
      await finish();
      expect(find.text('المفتاح'), findsOneWidget);
      var held = false;
      for (var i = 0; i < 50 && !held; i++) {
        await t.pump(const Duration(milliseconds: 20));
        held = await t.runAsync(() async {
              server.stdin.writeln('held');
              await server.stdin.flush();
              return (await next()) == 'held';
            }) ??
            false;
      }
      expect(held, isTrue);
      await phase('expiry');
      await play();
      await finish();
      expect(find.textContaining('تعذّر تشغيل الحلقة'), findsOneWidget);
      expect(find.byType(VideoPlayerHdr), findsNothing);
      expect(files, hasLength(1));
      expect(empty, findsOneWidget);
      await phase('expired');
      await reenter();
      await phase('resumeArt');
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await finish();
      expect(empty, findsOneWidget);
      expect(find.byKey(const ValueKey('r27-s1')), findsNothing);
      expect(find.textContaining('المفتاح'), findsNothing);
      expect(cover, findsNothing);
      expect(backdrop, findsNothing);
      expect(temp.listSync(), isEmpty);
      expect(files, hasLength(1));
      return;
    }
    if (schedule) {
      await t.tap(find.text('جدول العرض'));
      await finish();
      expect(find.text('لا توجد مواعيد معلنة'), findsOneWidget);
      await phase('announce');
      final refreshSlots = find.text('تحديث المواعيد');
      expect(Directionality.of(t.element(refreshSlots)), TextDirection.rtl);
      await t.tap(refreshSlots);
      await finish();
      expect(find.text('قادمة'), findsOneWidget);
      expect(find.textContaining('المفتاح'), findsNothing);
      final local = DateTime.utc(2027, 2, 9, 22, 30).toLocal();
      if (Platform.environment['TZ'] == 'Asia/Riyadh') {
        expect(find.text('2027-02-10 01:30'), findsOneWidget);
      }
      expect(find.text(local.toString().substring(0, 16)), findsOneWidget);
      await phase('due');
      expect(Focus.of(t.element(refreshSlots)).hasFocus, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await finish();
      expect(find.text('متاحة الآن'), findsOneWidget);
      await phase('later');
      await t.tap(refreshSlots);
      await finish();
      expect(find.text('متاحة الآن'), findsOneWidget);
      await t.tap(find.text('العودة للفهرس'));
      await finish();
      expect(find.textContaining('سر الميناء'), findsWidgets);
      await t.tap(find.text('جدول العرض'));
      await finish();
      await phase('withdraw');
      await t.tap(refreshSlots);
      await finish();
      expect(find.text('لا توجد مواعيد معلنة'), findsOneWidget);
      expect(find.text('متاحة الآن'), findsNothing);
      await phase('announce');
      await phase('due');
      await t.tap(refreshSlots);
      await finish();
      expect(find.text('متاحة الآن'), findsOneWidget);
      await phase('revoke');
      await t.tap(refreshSlots);
      await finish();
      expect(find.text('متاحة الآن'), findsNothing);
      expect(find.text('انتهت الجلسة أو سُحبت الصلاحية'), findsOneWidget);
      expect(files, isEmpty);
      return;
    }
    await phase('publish');
    if (pages) {
      await phase('pages');
      await refresh();
      final more = find.byKey(const ValueKey('more'));
      final last = find.byKey(const ValueKey('r27-s52'));
      Future<void> tapVisible(Finder target) async {
        await t.ensureVisible(target);
        await settle();
        await t.tap(target);
        await finish();
      }

      expect(last, findsNothing);
      await tapVisible(more);
      expect(more, findsNothing);
      expect(last, findsOneWidget);
      final next = find.byKey(const ValueKey('r27-s51'));
      expect(Focus.of(t.element(next)).hasPrimaryFocus, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await finish();
      expect(find.text('قصة 51'), findsOneWidget);
      await tapVisible(last);
      expect(find.text('قصة 51'), findsNothing);
      expect(find.text('قصة 52'), findsOneWidget);
      expect(find.text('المفتاح'), findsNothing);
      await play('قصة 52');
      await checkPlayer();
      await phase('hideLast');
      await play('قصة 52');
      await finish();
      expect(find.textContaining('تعذّر تشغيل الحلقة'), findsOneWidget);
      expect(files, hasLength(1));
      await tapVisible(find.text('تحديث'));
      expect(last, findsNothing);
      expect(find.text('قصة 52'), findsNothing);
      await tapVisible(more);
      expect(next, findsOneWidget);
      expect(last, findsNothing);
      await tapVisible(find.text('تحديث'));
      await phase('revoke');
      await tapVisible(more);
      expect(find.text('انتهت الجلسة أو سُحبت الصلاحية'), findsOneWidget);
      expect(find.byKey(const ValueKey('r27-s1')), findsNothing);
      expect(files, hasLength(1));
      return;
    }
    await phase('expand');
    await phase('art');
    Finder art(int id, bool cover) =>
        find.byKey(ValueKey('art-r27-s$id-$cover'));
    Future<void> decoded(int id, bool cover, int max) async {
      final target = art(id, cover);
      for (var n = 0; n < 180 && target.evaluate().isEmpty; n++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      final image = t.widget<RawImage>(target).image!;
      expect(image.width, inInclusiveRange(1, max));
      expect(image.height, lessThan(540));
    }

    await refresh();
    final first = find.byKey(const ValueKey('r27-s1'));
    final second = find.byKey(const ValueKey('r27-s2'));
    expect(Directionality.of(t.element(first)), TextDirection.rtl);
    expect(find.text('المفتاح'), findsOneWidget);
    await decoded(1, true, 64);
    expect(art(1, false), findsNothing);
    await t.tap(first);
    await settle();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await settle();
    expect(Focus.of(t.element(second)).hasPrimaryFocus, isTrue);
    expect(find.text('المفتاح'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await finish();
    expect(find.text('المفتاح'), findsNothing);
    expect(find.text('المسافر'), findsOneWidget);
    expect(find.text('الوعد'), findsOneWidget);
    await t.tap(find.text('المسافر'));
    await settle();
    await t.tap(find.text('رجوع'));
    await settle();
    expect(
        Focus.of(t.element(find.byKey(const ValueKey('r27-e3'))))
            .hasPrimaryFocus,
        isTrue);
    Future<void> capture(String name) async {
      if (dir == null) return;
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$dir/ramadan-catalog-$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await decoded(2, true, 64);
    await decoded(2, false, 400);
    expect(art(1, true), findsNothing);
    await capture('wide');
    t.view.physicalSize = const Size(400, 880);
    await settle();
    await t.tap(find.byKey(const ValueKey('r27-s3')));
    await finish();
    expect(find.text('المسافر'), findsNothing);
    expect(find.text('الرسالة'), findsOneWidget);
    await decoded(3, true, 36);
    await decoded(3, false, 180);
    await capture('phone');
    await t.tap(first);
    await finish();
    expect(find.text('الرسالة'), findsNothing);
    t.view.physicalSize = const Size(1280, 720);
    await settle();
    await play();
    await checkPlayer();
    expect(
        Focus.of(t.element(find.byKey(const ValueKey('r27-e1'))))
            .hasPrimaryFocus,
        isTrue);
    await decoded(1, true, 64);
    await phase('withdraw');
    await play();
    await finish();
    expect(find.textContaining('تعذّر تشغيل الحلقة'), findsOneWidget);
    await refresh();
    expect(first, findsNothing);
    expect(art(1, true), findsNothing);
    expect(find.text('المفتاح'), findsNothing);
    expect(find.text('الوعد'), findsOneWidget);
    await phase('publish');
    await refresh();
    await t.tap(first);
    await finish();
    await decoded(1, true, 64);
    await phase('beforeLogout');
    await t.tap(find.text('خروج'));
    // Logout keeps the old shelf offstage until the CSRF POST completes.
    for (var n = 0; n < 180 && find.byType(TextField).evaluate().isEmpty; n++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
    expect(find.byType(TextField), findsOneWidget);
    expect(find.textContaining('تعذّر تأكيد الخروج'), findsNothing);
    await finish();
    await phase('afterLogout');
    expect(art(1, true), findsNothing);
    await t.enterText(find.byType(TextField), password);
    await t.tap(find.text('دخول'));
    await finish();
    await decoded(1, true, 64);
    await phase('revoke');
    await play();
    await finish();
    expect(find.text('انتهت الجلسة أو سُحبت الصلاحية'), findsOneWidget);
    expect(find.textContaining('المفتاح'), findsNothing);
    expect(second, findsNothing);
    expect(art(1, true), findsNothing);
    expect(files, hasLength(1));
    await t.pageBack();
    await settle();
    expect(find.text('الحلقة ١ · المفتاح'), findsOneWidget);
  }

  if (expiry) {
    testWidgets('CMS expiry episode and late art', (t) => journey(t));
    testWidgets('CMS expiry stale channel selection',
        (t) => journey(t, channels: true, staleChannel: true));
    testWidgets(
        'CMS expiry rolling channel', (t) => journey(t, channels: true));
    return;
  }
  if (Platform.environment['R27_TEST_WINDOW'] == '1') {
    testWidgets('CMS rolling channel probe', (t) => journey(t, channels: true));
    return;
  }
  if (Platform.environment['R27_TEST_SCHEDULE'] == '1') {
    testWidgets('CMS schedule boundary and revocation',
        (t) => journey(t, schedule: true));
    return;
  }
  testWidgets('CMS channels HLS local playlist and revocation',
      (t) => journey(t, channels: true, hls: true));
  testWidgets('CMS channels select, withdraw and revoke through reader route',
      (t) => journey(t, channels: true));
  testWidgets('CMS video from episode button to isolated Android boundary',
      (t) => journey(t));
  testWidgets('CMS second page via remote, refresh, withdrawal and revocation',
      (t) => journey(t, pages: true));
}

class _Platform extends VideoPlayerPlatform {
  @override
  Future<void> init() async {}
  @override
  Widget buildView(int id) => const SizedBox();
  @override
  Future<void> dispose(int id) async {}
}

bool validPlaylist(File file) {
  if (!file.path.endsWith('/index.m3u8') ||
      file.parent.listSync().length != 3) {
    return false;
  }
  final lines = file.readAsLinesSync();
  if (lines.any((line) => line.contains('URI') || line.contains('://')) ||
      lines.where((s) => !s.startsWith('#')).join(',') != '0.ts,1.ts') {
    return false;
  }
  for (final name in ['0.ts', '1.ts']) {
    final bytes = File.fromUri(file.parent.uri.resolve(name)).readAsBytesSync();
    if (bytes.length < 188 || bytes.first != 0x47 || bytes.length % 188 != 0) {
      return false;
    }
  }
  return true;
}

List<int> header(File file) {
  final input = file.openSync();
  try {
    return input.readSync(8);
  } finally {
    input.closeSync();
  }
}

class _Clip extends VideoPlayerHdrController {
  _Clip(super.file, this.fail) : super.file();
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

Future<void> loadCaptureFonts(String? dir) async {
  if (dir == null) return;
  Future<ByteData> read(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());
  for (final entry in {
    'Arabic': [
      '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf',
      '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf',
    ],
    'Latin': ['/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'],
    'MaterialIcons': [
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ]
  }.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      loader.addFont(read(path));
    }
    await loader.load();
  }
}
