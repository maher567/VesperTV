// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';

import 'package:html/parser.dart' as html;
import 'package:xml/xml.dart';

String cleanFootball(String text) => text
    .toLowerCase()
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp('[ً-ْـ]'), '')
    .replaceAll(RegExp(r'[^a-z0-9ء-ي]+'), ' ')
    .trim();

const _clubs = {
  'manchester united': ['مانشستر يونايتد', 'مان يونايتد'],
  'manchester city': ['مانشستر سيتي', 'مان سيتي'],
  'arsenal': ['ارسنال'],
  'chelsea': ['تشيلسي'],
  'liverpool': ['ليفربول'],
  'tottenham hotspur': ['توتنهام'],
  'newcastle united': ['نيوكاسل'],
  'aston villa': ['استون فيلا'],
  'everton': ['ايفرتون'],
  'west ham united': ['وست هام'],
  'brighton & hove albion': ['برايتون'],
  'crystal palace': ['كريستال بالاس'],
  'real madrid': ['ريال مدريد'],
  'barcelona': ['برشلونه'],
  'atletico madrid': ['اتلتيكو مدريد'],
  'atlético madrid': ['اتلتيكو مدريد'],
  'real sociedad': ['ريال سوسيداد'],
  'valencia': ['فالنسيا'],
  'sevilla': ['اشبيليه'],
  'villarreal': ['فياريال'],
  'deportivo la coruña': ['ديبورتيفو'],
  'deportivo la coruna': ['ديبورتيفو'],
  'juventus': ['يوفنتوس'],
  'internazionale': ['انتر ميلان', 'انترميلان'],
  'ac milan': ['ميلان'],
  'napoli': ['نابولي'],
  'as roma': ['روما'],
  'atalanta': ['اتالانتا'],
  'bayern munich': ['بايرن ميونخ', 'بايرن ميونيخ'],
  'borussia dortmund': ['دورتموند'],
  'bayer leverkusen': ['ليفركوزن'],
  'paris saint-germain': ['باريس سان جيرمان'],
  'marseille': ['مارسيليا'],
  'as monaco': ['موناكو'],
  'al nassr': ['النصر'],
  'al hilal': ['الهلال'],
  'al ittihad': ['الاتحاد'],
  'al ahli': ['الاهلي'],
  'al kholood': ['الخلود'],
  'inter miami cf': ['انتر ميامي'],
};

bool _team(String title, String team) {
  final key = team
      .toLowerCase()
      .replaceAll('-', ' ')
      .replaceAll(RegExp(r'\s+fc$'), '')
      .trim();
  final names = _clubs[key] ?? _clubs[team.toLowerCase()] ?? [];
  final text = ' ${cleanFootball(title)} ';
  return [team, ...names]
      .map(cleanFootball)
      .any(
        (n) =>
            n.length > 2 && (text.contains(' $n ') || text.contains(' و$n ')),
      );
}

bool matchSummary(String title) {
  final t = cleanFootball(title);
  return RegExp(
        r'ملخص (?:و اهداف |واهداف |موسع |مطول |كامل |مباراه |لقاء |المباراه )',
      ).hasMatch('$t ') &&
      !RegExp(
        'لمسات|الشوط|اهداف اليوم|هدف واحد|ركلات الترجيح فقط|مباشر|دقيقه واحده|سريع|مختصر|تدريبات|بدون تعليق|تعليق انجليزي',
      ).hasMatch(t);
}

String? commentator(String description) {
  final name = RegExp(
    r'(?:ب?تعليق(?: المعلق)?|المعلق)\s*[:：-]?\s*([ء-ي]+(?: [ء-ي]+){1,3})',
  ).firstMatch(description)?.group(1);
  if (name == null || name.startsWith('عربي') || name.startsWith('انجليزي'))
    return null;
  return name
      .split(RegExp(' على | في | عبر | من | اليوم| قناه| قناة'))
      .first
      .trim();
}

class ArabicHighlight {
  const ArabicHighlight(
    this.title,
    this.source,
    this.published, {
    this.youtube,
    this.page,
    this.thumbnail,
    this.voice,
    this.views,
    this.seconds,
  });
  final String title, source;
  final DateTime published;
  final String? youtube, thumbnail, voice;
  final Uri? page;
  final int? views, seconds;
  bool matches(String home, String away, DateTime kickoff) {
    final age = published.toUtc().difference(kickoff.toUtc()).inMinutes;
    return age >= 0 && age <= 4320 && _team(title, home) && _team(title, away);
  }
}

List<ArabicHighlight> readChannel(String body, String channel) {
  final clips = <ArabicHighlight>[];
  for (final entry in XmlDocument.parse(body).findAllElements('entry')) {
    String field(String key) =>
        entry.findAllElements(key).firstOrNull?.innerText.trim() ?? '';
    final title = field('title'),
        id = field('yt:videoId'),
        desc = field('media:description');
    final date = DateTime.tryParse(field('published'));
    if (date == null ||
        !RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(id) ||
        !matchSummary(title) ||
        entry
            .findElements('link')
            .any((e) => e.getAttribute('href')?.contains('/shorts/') == true))
      continue;
    clips.add(
      ArabicHighlight(
        title,
        channel,
        date,
        youtube: id,
        voice: commentator('$title\n$desc'),
        views: int.tryParse(
          entry
                  .findAllElements('media:statistics')
                  .firstOrNull
                  ?.getAttribute('views') ??
              '',
        ),
        thumbnail: 'https://i.ytimg.com/vi/$id/mqdefault.jpg',
      ),
    );
  }
  return clips;
}

List<String> publisherIds(String body) => html
    .parse(body)
    .querySelectorAll('#news-list .video')
    .where((e) => matchSummary(e.querySelector('h3')?.text ?? ''))
    .map((e) => e.attributes['data-val'] ?? '')
    .where(RegExp(r'^\d{1,10}$').hasMatch)
    .toSet()
    .toList();

ArabicHighlight? readPublisher(String body, String id) {
  for (final script
      in html
          .parse(body)
          .querySelectorAll('script[type="application/ld+json"]')) {
    dynamic item;
    try {
      item = jsonDecode(script.text);
    } catch (_) {
      continue;
    }
    if (item is! Map || item['@type'] != 'VideoObject') continue;
    final title = item['name'].toString(),
        desc = item['description'].toString();
    final date = DateTime.tryParse('${item["uploadDate"]}');
    final duration = RegExp(r'^PT(?:(\d+)M)?(?:(\d+)S)?$')
        .firstMatch('${item["duration"]}');
    final seconds =
        (int.tryParse(duration?[1] ?? '') ?? 0) * 60 +
        (int.tryParse(duration?[2] ?? '') ?? 0);
    final voice = commentator(desc);
    if (!matchSummary(title) ||
        date == null ||
        seconds < 240 ||
        (!desc.contains('تعليق عربي') && voice == null))
      continue;
    final thumb = Uri.tryParse('${item["thumbnailUrl"]}');
    final stats = item['interactionStatistic'];
    return ArabicHighlight(
      title,
      'بطولات',
      date,
      voice: voice,
      seconds: seconds,
      views:
          stats is Map &&
              stats['interactionType'].toString().contains('WatchAction')
          ? int.tryParse('${stats["userInteractionCount"]}')
          : null,
      thumbnail: thumb?.scheme == 'https' && thumb?.host == 'img.btolat.com'
          ? thumb.toString()
          : null,
      page: Uri.https('www.btolat.com', '/video/$id'),
    );
  }
  return null;
}
