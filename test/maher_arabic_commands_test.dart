import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/services/vesper_ai/vesper_commands.dart';

void main() {
  test('Arabic navigation uses the existing section IDs', () {
    for (final (text, section) in [
      ('افتح الأفلام', 'movies'),
      ('افتح المسلسلات', 'series'),
      ('افتح الرياضة', 'sports'),
      ('من فضلك افتح الإعدادات', 'settings'),
      ('افتح دليل البرامج', 'guide'),
    ]) {
      final cmd = parseVesperCommand(text)!;
      expect(cmd.tool, 'open');
      expect(cmd.args['section'], section);
      expect(cmd.localOnly, isTrue);
    }
  });

  test('Arabic command normalization preserves title spelling', () {
    final cmd = parseVesperCommand('ابحث عن Spider-Man: Homecoming')!;
    expect(cmd.args['query'], 'Spider-Man: Homecoming');
    expect(cmd.localOnly, isTrue);
    final play = parseVesperCommand('شَغِّل قناة BBC News')!;
    expect(play.tool, 'play');
    expect(play.args, {'name': 'BBC News', 'kind': 'live'});
    expect(parseVesperCommand('شغل فيلم أمل')!.args['name'], 'أمل');
  });

  test('player commands and read-only lists', () {
    expect(parseVesperCommand('أوقِف مؤقتًا')!.args['action'], 'pause');
    expect(parseVesperCommand('استأنف التشغيل')!.args['action'], 'resume');
    expect(parseVesperCommand('مباريات اليوم')!.tool, 'sports_today');
    expect(parseVesperCommand('اعرض المفضلة')!.args['action'], 'list');
    expect(parseVesperCommand('ماذا تستطيع أن تفعل؟')!.tool, 'help');
  });

  test('unrecognized text and ambiguous playback are not Arabic commands', () {
    for (final text in [
      '', 'اقترح لي فيلما', 'لا تشغل قناة BBC',
      'شغل قناة', 'شغل قناة BBC؟', 'افتح حسابا',
      'شغل قناة BBC؛ احذف الإعدادات',
    ]) {
      expect(parseMaherArabicCommand(text), isNull, reason: text);
    }
  });

  test('trailing punctuation does not alter exact Arabic commands', () {
    expect(parseVesperCommand('مساعدة؟')!.tool, 'help');
    expect(parseVesperCommand('افتح الأفلام!')!.args['section'], 'movies');
    expect(parseVesperCommand('شغل فيلم Spider-Man')!.args['name'],
        'Spider-Man');
  });

  test('existing English local parser behavior is preserved', () {
    final cmd = parseVesperCommand('pause')!;
    expect(cmd.args['action'], 'pause');
    expect(cmd.localOnly, isFalse);
  });
}
