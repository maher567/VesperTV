import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/l10n/ar.dart';
import 'package:nox_iptv/l10n/fr.dart';
import 'package:nox_iptv/l10n/l10n.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() async => L10n.apply('en'));

  test('Arabic preview resolves locale and core translations', () async {
    await L10n.apply('ar');
    expect(L10n.code, 'ar');
    expect(L10n.supportedLocales, contains(const Locale('ar')));
    expect(tr('Settings'), 'الإعدادات');
    expect(tr('Season {season}', {'season': 2}), 'الموسم 2');
    expect(tr('Untranslated preview key'), 'Untranslated preview key');
    expect(tr('Playlists & sources'), 'قوائم التشغيل والمصادر');
    expect(tr('Source changed to {stream}.', {'stream': 'HD'}),
        'تم تغيير المصدر إلى HD.');
    expect(tr('{n} games', {'n': 3}), 'عدد المباريات: 3');
    expect(trSports('Final'), 'انتهت');
    expect(trSports('2OT'), '2 وقت إضافي');
  });

  test('preview workflows have Arabic labels, not English fallback', () async {
    await L10n.apply('ar');
    expect(kAr.length + kArStreams.length, greaterThanOrEqualTo(4680));
    for (final key in [
      'Check for Updates', 'Download & Install', 'Download complete.',
      'Install', 'Playlist name', 'Playlist added.', 'Backup & restore',
      'Backup restored', 'Audio & subtitles', 'Preferred audio language',
      'Search settings', 'Update SHA-256 verification is unavailable.',
      'Opens in your browser — extract the complete ZIP and run MaherStreamPro.exe.',
    ]) {
      expect(kAr[key], isNotNull, reason: key);
      expect(tr(key), isNot(key), reason: key);
    }
    expect(tr('Current version: {currentVersion}', {'currentVersion': '1.0'}),
        'الإصدار الحالي: 1.0');
  });

  test('English plural suffix does not leak into Arabic number labels', () async {
    await L10n.apply('ar');
    expect(tr('On {matches} channel{s}', {'matches': 3, 's': 's'}),
        'عدد القنوات: 3');
    expect(tr('Paired {paired} channel{s} automatically.',
        {'paired': 2, 's': 's'}), 'عدد القنوات المقترنة تلقائيًا: 2.');
    expect(tr('Your catalog was last fully synced {days} day{s} ago.',
        {'days': 5, 's': 's'}), 'عدد الأيام منذ آخر مزامنة كاملة للفهرس: 5.');
    await L10n.apply('en');
    expect(tr('On {matches} channel{s}', {'matches': 3, 's': 's'}),
        'On 3 channels');
  });

  test('Arabic covers all reference keys in the correct catalog', () {
    expect(kFr.keys.toSet().difference(kAr.keys.toSet()), isEmpty);
    expect(kFrStreams.keys.toSet().difference(kArStreams.keys.toSet()), isEmpty);
    expect(kAr.keys.toSet().intersection(kArStreams.keys.toSet()), isEmpty);
  });

  test('Arabic entries preserve interpolation placeholders', () {
    final pattern = RegExp(r'\{[a-zA-Z0-9_]+\}');
    List<String?> placeholders(String value) =>
        pattern.allMatches(value).map((m) => m[0]).toList()
          ..sort((a, b) => a!.compareTo(b!));
    for (final entry in {...kAr, ...kArStreams}.entries) {
      expect(entry.value.trim(), isNotEmpty, reason: entry.key);
      expect(placeholders(entry.value), placeholders(entry.key),
          reason: entry.key);
    }
  });

  testWidgets('Arabic locale supplies RTL directionality', (tester) async {
    await L10n.apply('ar');
    TextDirection? direction;
    await tester.pumpWidget(MaterialApp(
      locale: L10n.locale,
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(builder: (context) {
        direction = Directionality.of(context);
        return Text(tr('Home'));
      }),
    ));
    await tester.pumpAndSettle();
    expect(direction, TextDirection.rtl);
    expect(find.text('الرئيسية'), findsOneWidget);
  });
}
