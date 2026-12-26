// SPDX-License-Identifier: GPL-3.0-only
import '../widgets/maher_showcase.dart';
import '../widgets/pair_cards.dart';
import '../models/series_blurbs.dart';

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
      // Stable identity allows normal resume and completion tracking.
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
    if (series) {
      final cards = <SeriesTile>[
        for (final t in shahid)
          SeriesTile(
            t.name,
            t.image(0),
            'شاهد · ${t.episodes.length} حلقة',
            seriesBlurbs[t.episodes.first.$1] ?? t.name,
            () => openShahidTitle(context, t),
          ),
        for (final t in arabicTitles)
          SeriesTile(
            t.name,
            t.cover,
            'رؤيا · ${t.episodes.length} حلقة',
            seriesBlurbs[t.id] ?? t.name,
            () => openRoyaTitle(context, t),
          ),
        for (final t in titles)
          SeriesTile(
            t.name(ar),
            t.videos.first.cover,
            '${t.year} · ${t.videos.length} حلقة',
            t.year == 1954
                ? 'يفك شرلوك هولمز والدكتور واطسون ألغاز الجرائم في لندن.'
                : 'يحمي روبن هود ورفاقه أهل شيروود من ظلم الحاكم.',
            () => openFreeTitle(context, t),
          ),
      ];
      return LayoutBuilder(
        builder: (ctx, box) {
          final scale = MediaQuery.textScalerOf(ctx).scale(15) / 15;
          final width = (box.maxWidth - 36) / 2;
          return CustomScrollView(
            key: PageStorageKey('series-$query'),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (query.trim().isEmpty) ...[
                        MaherShowcase.series(
                          context,
                          (MediaQuery.sizeOf(context).height * .33).clamp(
                            150.0,
                            430.0,
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      Text(
                        cards.isEmpty ? 'لا توجد نتائج' : freeHeading(true),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      if (shahid.isNotEmpty)
                        const Text(
                          'قد تتطلب أعمال شاهد اشتراكًا بحسب البلد.',
                          style: TextStyle(color: Colors.white70),
                        ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 130),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 14,
                    mainAxisExtent:
                        (width * 9 / 16).clamp(92.0, 320.0) + 36 + 112 * scale,
                  ),
                  itemCount: cards.length,
                  itemBuilder: (_, i) => cards[i],
                ),
              ),
            ],
          );
        },
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 120),
      children: [
        Text(
          freeHeading(series),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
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
