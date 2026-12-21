// SPDX-License-Identifier: GPL-3.0-only
import '../widgets/maher_showcase.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/channel.dart';
import '../models/free_catalog.dart';
import '../models/roya_catalog.dart';
import '../models/shahid_catalog.dart';
import 'roya_library.dart';
import 'public_video.dart';
import '../widgets/game_highlights_sheet.dart' show playTransientChannels;

String freeHeading(bool series) => L10n.code == 'ar'
    ? (series ? 'مكتبة المسلسلات' : 'أفلام مجانية')
    : (series ? 'Series library' : 'Free movies');

Future<void> openFreeTitle(BuildContext context, FreeTitle title) async {
  final ar = L10n.code == 'ar';
  final name = title.name(ar);
  final episodes = title.videos.length > 1;
  Future<void> start(BuildContext ctx, int i) async {
    final video = title.videos[i];
    final raw = 'arc_vod_free_${video.item}_$i';
    final channel = Channel(
      id: 'free::$raw',
      rawId: raw,
      playlistId: 'free',
      name: episodes ? '$name · ${i + 1} · ${video.label}' : name,
      group: name,
      url: video.url,
      logoUrl: video.cover,
      onDemand: true,
      transientPlayback: true,
    );
    await openPublicVideo(
      ctx,
      channel.name,
      Uri.parse(video.url),
      native: () => playTransientChannels(ctx, [channel], 0),
    );
  }

  if (!episodes) return start(context, 0);
  await openArchiveEpisodes(context, title, name, start);
}

class FreeLibrary extends StatelessWidget {
  const FreeLibrary({super.key, required this.series, this.query = ''});
  final bool series;
  final String query;
  @override
  Widget build(BuildContext context) {
    final ar = L10n.code == 'ar';
    final shahid = shahidSeries
        .where((t) => series && t.name.contains(query.trim()))
        .toList();
    final arabicTitles = (series ? freeRoyaSeries : royaMovies)
        .where((t) => t.name.contains(query.trim()))
        .toList();
    final titles = (series ? freeSeries : freeMovies)
        .where(
          (t) => '${t.en} ${t.ar}'.toLowerCase().contains(
            query.trim().toLowerCase(),
          ),
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 120),
      children: [
        if (series && query.trim().isEmpty) ...[
          MaherShowcase.series(context,(MediaQuery.sizeOf(context).height*.33).clamp(170.0,430.0)),
          const SizedBox(height:18),
        ],
        Text(
          freeHeading(series),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        if (shahid.isNotEmpty) ...[
          Text(
            ar
                ? 'شاهد · دراما سورية وعربية ومواسم رمضان · قد يتطلب اشتراكًا'
                : 'Shahid · Regional availability and subscription may apply',
          ),
          for (final t in shahid)
            Card(
              child: ListTile(
                title: Text(t.name),
                subtitle: Text('شاهد · ${t.episodes.length} حلقة'),
                leading: Image.network(
                  t.image(0),
                  width: 74,
                  height: 54,
                  cacheWidth: 148,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(Icons.tv),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openShahidTitle(context, t),
              ),
            ),
          const SizedBox(height: 18),
        ],
        if (arabicTitles.isNotEmpty) ...[
          Text(
            ar
                ? 'أعمال عربية · مشغّل مدمج من رؤيا'
                : 'Arabic titles · Roya TV player',
          ),
          for (final t in arabicTitles)
            Card(
              child: ListTile(
                title: Text(t.name),
                subtitle: Text(ar ? 'رؤيا' : 'Roya TV'),
                leading: Image.network(
                  t.cover,
                  width: 74,
                  height: 54,
                  cacheWidth: 148,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(Icons.local_movies),
                ),
                trailing: Icon(
                  series ? Icons.chevron_right : Icons.play_circle_outline,
                ),
                onTap: () => openRoyaTitle(context, t),
              ),
            ),
          const SizedBox(height: 18),
        ],
        if (titles.isNotEmpty)
          Text(
            ar
                ? 'كلاسيكيات من Internet Archive • بلغة العمل الأصلية'
                : 'Internet Archive classics • Original language',
          ),
        const SizedBox(height: 14),
        if (titles.isEmpty && arabicTitles.isEmpty && shahid.isEmpty)
          Text(ar ? 'لا توجد نتائج' : 'No results'),
        for (final t in titles)
          Card(
            child: ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: Image.network(
                  t.videos.first.cover,
                  width: 74,
                  height: 54,
                  cacheWidth: 148,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(
                    width: 74,
                    child: Icon(Icons.movie_outlined),
                  ),
                ),
              ),
              title: Text(t.name(ar)),
              subtitle: Text(
                [
                  if (ar) t.en,
                  '${t.year}',
                  if (series) '${t.videos.length} ${ar ? "حلقة" : "episodes"}',
                ].join(' · '),
              ),
              trailing: Icon(
                series ? Icons.chevron_right : Icons.play_circle_outline,
              ),
              onTap: () => openFreeTitle(context, t),
            ),
          ),
      ],
    );
  }
}
