import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'capture_fonts.dart';
import 'connected.dart' as preview;

// IOClient is restricted by _Viewer to this fixture's exact loopback origin.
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
    if (!await lines.moveNext().timeout(const Duration(seconds: 5))) {
      throw StateError('fixture exited');
    }
    return lines.current;
  }

  late int port;
  setUpAll(() async {
    await loadCaptureFonts(dir);
    server = await Process.start(
        'python3', ['-B', 'experiments/ramadan/scenario.py']);
    server.stderr.transform(utf8.decoder).listen(stderr.write);
    lines = StreamIterator(
        server.stdout.transform(utf8.decoder).transform(const LineSplitter()));
    port = int.parse(await next());
  });
  tearDownAll(() async {
    server.stdin.writeln("stop");
    await server.stdin.flush();
    expect(await server.exitCode, 0);
    await lines.cancel();
  });
  testWidgets('loopback publication, OK, back and revocation', (t) async {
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
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      for (var n = 0;
          n < 100 &&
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
      expect(find.textContaining('اللقاء'), findsNothing);
      await settle();
    }

    await t.pumpWidget(RepaintBoundary(
        key: key,
        child:
            preview.connectedApp(port, family: dir == null ? null : 'Arabic')));
    await settle();
    expect(find.text('لا توجد حلقات متاحة حاليًا'), findsOneWidget);
    await reload('before');
    expect(find.text('حكايات المساء'), findsOneWidget);
    expect(find.textContaining('البداية'), findsOneWidget);
    expect(find.textContaining('اللقاء'), findsNothing);
    await reload('release');
    expect(find.textContaining('اللقاء'), findsOneWidget);
    expect(Directionality.of(t.element(find.text('حكايات المساء'))),
        TextDirection.rtl);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'r27-e1');
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'r27-e2');
    final details = find.byKey(const Key('episode-details'));
    expect(details, findsNothing);
    if (dir != null) {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$dir/Ramadan-Connected.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await t.pumpAndSettle();
    expect(details, findsOneWidget);
    expect(find.text('اللقاء'), findsOneWidget);
    await t.tap(find.text('رجوع'));
    await t.pumpAndSettle();
    expect(details, findsNothing);
    await reload('revoke');
    expect(find.text('تعذر تحميل الحلقات'), findsOneWidget);
    expect(find.text('حكايات المساء'), findsNothing);
    expect(find.textContaining('البداية'), findsNothing);
    expect(find.textContaining('اللقاء'), findsNothing);
    await phase('audit');
    expect(t.takeException(), isNull);
  });
}
