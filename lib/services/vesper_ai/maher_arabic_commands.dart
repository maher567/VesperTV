// SPDX-License-Identifier: GPL-3.0-only
part of 'vesper_commands.dart';

/// Deterministic Arabic commands; only command words are normalized.
/// Title/channel arguments keep their original spelling.
String _arabicCommandWord(String text) => text
    .replaceAll(RegExp(r'[\u0610-\u061a\u064b-\u065f\u0670\u0640]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي');

VesperCommand? parseMaherArabicCommand(String spoken) {
  final raw = spoken.trim();
  if (raw.isEmpty || raw.length > 512) return null;
  final words = RegExp(r'\S+').allMatches(raw).toList();
  final normalized = [
    for (final word in words) _arabicCommandWord(word.group(0)!),
  ];
  var first = 0;
  if (normalized.length > 2 &&
      normalized[0] == 'من' &&
      normalized[1] == 'فضلك') {
    first = 2;
  }
  final phrase = normalized.skip(first).join(' ')
      .replaceFirst(RegExp(r'[؟?!،.]+$'), '');
  const player = {
    'اوقف مؤقتا': 'pause',
    'ايقاف مؤقت': 'pause',
    'استانف التشغيل': 'resume',
    'تابع التشغيل': 'resume',
    'اوقف التشغيل': 'stop',
    'الحلقة التالية': 'next_episode',
    'الحلقة السابقة': 'previous_episode',
    'القناة التالية': 'channel_up',
    'القناة السابقة': 'channel_down',
    'العودة الي البث المباشر': 'back_to_live',
    'اعرض الترجمات': 'subtitles',
    'اعرض المسارات الصوتية': 'audio_tracks',
  };
  if (player[phrase] case final action?) {
    return VesperCommand('player', {'action': action}, true);
  }
  const exact = {
    'مساعدة': 'help',
    'ماذا تستطيع ان تفعل': 'help',
    'ماذا يعرض الان': 'now_playing',
    'مباريات اليوم': 'sports_today',
    'اعرض مباريات اليوم': 'sports_today',
    'المشاهدات الاخيرة': 'recent',
  };
  if (exact[phrase] case final tool?) {
    return VesperCommand(tool, const {}, true);
  }
  if (phrase == 'اعرض المفضلة') {
    return const VesperCommand('favorites', {'action': 'list'}, true);
  }
  if (phrase == 'اعرض قائمة المشاهدة') {
    return const VesperCommand('watchlist', {'action': 'list'}, true);
  }
  const sections = {
    'الرئيسية': 'home',
    'الافلام': 'movies',
    'المسلسلات': 'series',
    'الرياضة': 'sports',
    'القنوات': 'tv',
    'البث المباشر': 'tv',
    'دليل البرامج': 'guide',
    'مركز الوسائط': 'hub',
    'الاعدادات': 'settings',
    'البحث': 'search',
  };
  if (phrase.startsWith('افتح ')) {
    final section = sections[phrase.substring(5)];
    if (section != null) {
      return VesperCommand('open', {'section': section}, true);
    }
  }
  if (normalized.length - first >= 3) {
    final verb = normalized[first];
    final object = normalized[first + 1];
    final title = raw.substring(words[first + 2].start).trim();
    if (title.isEmpty || title.length > 200) return null;
    if (verb == 'ابحث' && object == 'عن') {
      return VesperCommand('open', {'section': 'search', 'query': title}, true);
    }
    if ((verb == 'شغل' || verb == 'تشغيل') &&
        !RegExp(r'[؟?\n\r؛;]').hasMatch(title)) {
      const kinds = {'قناة': 'live', 'فيلم': 'movie', 'مسلسل': 'series'};
      final kind = kinds[object];
      if (kind != null) {
        return VesperCommand('play', {'name': title, 'kind': kind}, true);
      }
    }
  }
  return null;
}
