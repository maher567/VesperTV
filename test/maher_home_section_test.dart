import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/l10n/l10n.dart';
import 'package:nox_iptv/widgets/maher_home_section.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() async => L10n.apply('en'));

  test('physical arrows follow the list direction and stay at edges', () {
    for (final direction in TextDirection.values) {
      final forwardRight = direction == TextDirection.ltr;
      int next(int index, bool right) => maherHomeNextIndex(
          index: index, count: 4, towardRight: right, direction: direction);
      expect(next(1, forwardRight), 2);
      expect(next(1, !forwardRight), 0);
      expect(next(3, forwardRight), 3);
      expect(next(0, !forwardRight), 0);
    }
  });

  test('empty list does not request a different index', () {
    expect(maherHomeNextIndex(index: 0, count: 0, towardRight: true,
        direction: TextDirection.rtl), 0);
  });

  testWidgets('section supports narrow and wide Arabic layouts', (tester) async {
    await L10n.apply('ar');
    Future<void> show(double width, double scale) async {
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Center(
              child: SizedBox(
                width: width,
                child: const MaherHomeSection(title: 'الأفلام الجديدة', count: 12),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('الأفلام الجديدة'), findsOneWidget);
    }
    await show(320, 1);
    expect(find.text('عدد العناصر: 12'), findsOneWidget);
    await show(180, 2);
    expect(find.text('عدد العناصر: 12'), findsNothing);
  });
}
