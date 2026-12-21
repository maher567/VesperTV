// SPDX-License-Identifier: GPL-3.0-only
import '../lib/models/arabic_highlight.dart';
import '../lib/utils/maher_tab_order.dart';

void main() {
  for (final rtl in [true, false]) {
    const ids = [
      'Home',
      'TV',
      'sports',
      'music',
      'search',
      'more',
      'seriesQuick',
      'moviesQuick',
      'quran',
    ];
    final order = maherTabs(ids, rtl: rtl);
    final middle = order.indexOf('Home');
    if ((rtl ? order.last : order.first) != 'TV' ||
        middle != order.length ~/ 2 ||
        order[middle - 1] != 'sports' ||
        order[middle + 1] != 'seriesQuick' ||
        order[middle + 2] != 'moviesQuick' ||
        order.toSet().length != ids.length)
      throw StateError('Order: $order');
  }
  const xml = '''<feed xmlns="http://www.w3.org/2005/Atom" xmlns:yt="http://www.youtube.com/xml/schemas/2015" xmlns:media="http://search.yahoo.com/mrss/">
 <entry><title>ملخص مباراة أرسنال ومانشستر يونايتد</title><published>2026-12-20T20:00:00Z</published><yt:videoId>0123456789A</yt:videoId><media:group><media:description>تعليق: عصام الشوالي</media:description><media:community><media:statistics views="12345"/></media:community></media:group></entry>
 <entry><title>هدف أرسنال الأول</title><published>2026-12-20T20:00:00Z</published><yt:videoId>0123456789B</yt:videoId></entry>
 </feed>''';
  final c = readChannel(xml, 'Test').single;
  if (c.voice != 'عصام الشوالي' ||
      c.views != 12345 ||
      !c.matches(
        'Arsenal',
        'Manchester United',
        DateTime.utc(2026, 12, 20, 16),
      ) ||
      c.matches('Arsenal', 'Manchester United', DateTime.utc(2026, 11, 20)) ||
      c.matches('Liverpool', 'Manchester United', DateTime.utc(2026, 12, 20)) ||
      matchSummary('ملخص الشوط الأول') ||
      matchSummary('ملخص لمسات لاعب') ||
      commentator('تعليق عربي') != null)
    throw StateError('Metadata and match selection');
  const article =
      '''<script type="application/ld+json">{"@type":"VideoObject","name":"ملخص مباراة ليفربول وتوتنهام","description":"تعليق عربي","duration":"PT10M56S","uploadDate":"2026-12-19T23:00:00Z"}</script>''';
  if (readPublisher(article, '1')?.seconds != 656 ||
      readPublisher(article.replaceAll('10M', '1M'), '1') != null ||
      readPublisher(article.replaceAll('تعليق عربي', 'English'), '1') != null)
    throw StateError('Publisher filters');
  print(
    'Passed tab positions in RTL/LTR, match identity, goal exclusion, Arabic metadata and minimum duration.',
  );
}
