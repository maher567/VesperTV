import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:flutter_test/flutter_test.dart';
import 'capture_fonts.dart';
import 'reader.dart' as preview;

// ReaderSession is pinned to the disposable server.
class _LocalBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get overrideHttpClient => false;
}

void main() {
  _LocalBinding();
  final dir = Platform.environment['PREVIEW_DIR'];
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
  setUpAll(() => loadCaptureFonts(dir));
  setUp(() async {
    server = await Process.start(
        'python3', ['-B', 'experiments/ramadan/reader_scenario.py']);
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
    expect(sent, isTrue);
    expect(hits, 0);
  });

  if (Platform.environment['R27_VIDEO'] == '1') {
    testWidgets('CMS video from episode button to media_kit boundary',
        (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1280, 800);
      addTearDown(t.view.reset);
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

      Future<void> play() async {
        await t.tap(find.textContaining('المفتاح'));
        await settle();
        await t.tap(find.text('تشغيل داخل التطبيق'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        await finish();
      }

      await phase('publish');
      await t.pumpWidget(preview.readerApp(port, open: (_, media) async {
        final file = File(media.uri);
        files.add(file);
        valid = file.isAbsolute &&
            media.httpHeaders == null &&
            media.extras == null &&
            !media.uri.contains('?') &&
            !media.uri.contains('://') &&
            file.readAsBytesSync().length > 1024 &&
            String.fromCharCodes(file.readAsBytesSync(), 4, 8) == 'ftyp';
      }));
      await t.enterText(find.byType(TextField), password);
      await t.tap(find.text('دخول'));
      await finish();
      await play();
      expect(valid, isTrue);
      expect(files.single.existsSync(), isFalse);
      await phase('withdraw');
      await play();
      expect(find.textContaining('تعذّر تشغيل الحلقة'), findsOneWidget);
      expect(files, hasLength(1));
      await phase('publish');
      await phase('revoke');
      await play();
      expect(find.text('انتهت الجلسة أو سُحبت الصلاحية'), findsOneWidget);
      expect(files, hasLength(1));
      await phase('grant');
      await phase('withdraw');
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets(
      'Django reader login, publication, withdrawal, logout, revocation and restart',
      (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1280, 720);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> phase(String value) async {
      final ack = await t.runAsync(() async {
        server.stdin.writeln(value);
        await server.stdin.flush();
        return next();
      });
      expect(ack, value);
    }

    Future<void> settle() async {
      for (var n = 0;
          n < 500 &&
              find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
          n++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await t.pump();
      }
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await t.pumpAndSettle();
    }

    Future<void> reload(String value) async {
      await phase(value);
      await t.tap(find.byKey(const ValueKey('reload')));
      await t.pump();
      expect(find.textContaining('المفتاح'), findsNothing);
      expect(find.text('سر الميناء'), findsNothing);
      await settle();
    }

    await t.pumpWidget(RepaintBoundary(
        key: key,
        child: preview.readerApp(port, family: dir == null ? null : 'Arabic')));
    Future<void> login() async {
      await t.enterText(find.byType(TextField), password);
      await t.tap(find.text('دخول'));
      await t.pump();
      await settle();
      expect(find.text('تعذّر الدخول'), findsNothing);
    }

    await login();
    expect(find.text('لا توجد حلقات متاحة حاليًا'), findsOneWidget);
    await reload('publish');
    expect(find.text('سر الميناء'), findsOneWidget);
    expect(find.textContaining('المفتاح'), findsOneWidget);
    if (dir != null) {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$dir/reader.png').writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    await t.tap(find.textContaining('المفتاح'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('episode-details')), findsOneWidget);
    await t.tap(find.text('رجوع'));
    await t.pumpAndSettle();
    await reload('withdraw');
    expect(find.text('لا توجد حلقات متاحة حاليًا'), findsOneWidget);
    expect(find.text('سر الميناء'), findsNothing);
    await reload('publish');
    expect(find.textContaining('المفتاح'), findsOneWidget);
    await phase('beforeLogout');
    await t.tap(find.text('خروج'));
    await t.pump();
    for (var n = 0; n < 100 && find.byType(TextField).evaluate().isEmpty; n++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump();
    }
    expect(find.byType(TextField), findsOneWidget);
    expect(find.textContaining('المفتاح'), findsNothing);
    await phase('afterLogout');
    await login();
    expect(find.textContaining('المفتاح'), findsOneWidget);
    for (final action in ['revoke', 'restart']) {
      await reload(action);
      expect(find.text('انتهت الجلسة أو سُحبت الصلاحية'), findsOneWidget);
      expect(find.text('سر الميناء'), findsNothing);
      expect(find.textContaining('المفتاح'), findsNothing);
      if (action == 'revoke') await phase('grant');
      await login();
      expect(find.textContaining('المفتاح'), findsOneWidget);
    }
    await t.pumpWidget(const SizedBox.shrink());
  });
}
