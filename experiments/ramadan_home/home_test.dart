import 'capture_fonts.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'main.dart' as preview;

void main() {
  final dir = Platform.environment['PREVIEW_DIR'];
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => loadCaptureFonts(dir));
  for (final tv in [true, false]) {
    testWidgets('RTL home TV=$tv', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = tv ? const Size(1280, 720) : const Size(390, 844);
      addTearDown(t.view.reset);
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(
          key: key,
          child: preview.RamadanApp(family: dir == null ? null : 'Arabic')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(Directionality.of(t.element(find.text('سرّ الميناء'))),
          TextDirection.rtl);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'continue');
      if (tv) {
        await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await t.pumpAndSettle();
        expect(FocusManager.instance.primaryFocus?.debugLabel, 'episode-0');
        await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await t.pumpAndSettle();
        expect(FocusManager.instance.primaryFocus?.debugLabel, 'episode-1');
      }
      expect(find.byKey(const Key('details')), findsNothing);
      if (dir != null) {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await t.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: tv ? 1.5 : 2);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('$dir/Vesper-${tv ? 'TV' : 'Phone'}.png')
              .writeAsBytes(data!.buffer.asUint8List());
          image.dispose();
        });
      }
      if (tv) {
        await t.sendKeyEvent(LogicalKeyboardKey.select);
      } else {
        await t.tap(find.byKey(const ValueKey('episode-1')));
      }
      await t.pumpAndSettle();
      expect(find.byKey(const Key('details')), findsOneWidget);
      await t.tap(find.text('رجوع'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('details')), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('loading and empty', (t) async {
    await t.pumpWidget(
        const preview.RamadanApp(state: preview.ShelfState.loading));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await t
        .pumpWidget(const preview.RamadanApp(state: preview.ShelfState.empty));
    expect(find.text('لا توجد حلقات متاحة حاليًا'), findsOneWidget);
    expect(find.byType(preview.EpisodeCard), findsNothing);
  });
}
