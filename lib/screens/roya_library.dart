// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/episode_details.dart';
import '../models/series_shelf.dart';
import '../models/series_credits.dart';
import '../models/series_blurbs.dart';
import '../models/free_catalog.dart';

import '../widgets/public_download_dialog.dart';

import '../models/roya_catalog.dart';
import '../models/shahid_catalog.dart';
import '../services/storage_service.dart';
import 'public_video.dart';
import 'publisher_player.dart';

Future<void> playLibraryEpisode(BuildContext context, int id, int index) async {
  final series = LibrarySeries.all[id]!;
  final storage = context.read<StorageService>();
  final recent = rememberEpisode(
    storage.libraryShelf(saved: false),
    id,
    series.episodes[index],
  );
  // The provider may require sign-in. Record an opening, never playback progress.
  storage.writeLibraryShelf(recent, saved: false).catchError((_) => false);
  if (series.shahid case final title?) return playShahid(context, title, index);
  return openPublicVideo(
    context,
    '${series.name} · ${series.roya!.episodes[series.episodes[index]]}',
    royaVideo(series.episodes[index]),
  );
}

class SaveSeriesButton extends StatelessWidget {
  const SaveSeriesButton(this.id, {super.key});
  final int id;
  @override
  Widget build(BuildContext context) {
    final storage = context.read<StorageService>();
    return ValueListenableBuilder<int>(
      valueListenable: storage.libraryChanges,
      builder: (context, _, __) {
        final key = id.toString();
        final saved = storage.libraryShelf(saved: true).contains(key);
        return IconButton(
          tooltip: saved
              ? 'إزالة من مسلسلاتي المفضلة'
              : 'إضافة إلى مسلسلاتي المفضلة',
          style: IconButton.styleFrom(backgroundColor: Colors.black54),
          icon: Icon(
            saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: saved ? const Color(0xffff7694) : Colors.white,
          ),
          onPressed: () async {
            final list = storage.libraryShelf(saved: true).toList();
            if (!list.remove(key)) list.insert(0, key);
            try {
              if (await storage.writeLibraryShelf(list, saved: true)) return;
            } catch (_) {}
            if (context.mounted)
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تعذّر حفظ المفضلة')),
              );
          },
        );
      },
    );
  }
}

Future<void> openShahidTitle(BuildContext context, ShahidSeries title) async {
  final viewer = context.read<StorageService>().getActiveViewerId();
  final seasons = shahidSeries.where((s) => s.slug == title.slug).toList()
    ..sort((a, b) => a.season.compareTo(b.season));
  var current = title;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => StatefulBuilder(
        builder: (context, update) {
          final selected = current;
          final id = selected.episodes.first.$1;
          return _Episodes(
            selected.name,
            selected.image(0),
            'maher.rating.$viewer.shahid.$id',
            List.generate(
              selected.episodes.length,
              (i) => MapEntry(i, 'الحلقة ${i + 1}'),
            ),
            (ctx, entry) => playLibraryEpisode(ctx, id, entry.key),
            key: ValueKey(id),
            seriesId: id,
            shahid: selected,
            seasons: seasons.length < 2
                ? null
                : Wrap(
                    spacing: 8,
                    children: [
                      for (final s in seasons)
                        ChoiceChip(
                          label: Text('الموسم ${s.season}'),
                          selected: s == selected,
                          onSelected: (active) {
                            if (active) update(() => current = s);
                          },
                        ),
                    ],
                  ),
          );
        },
      ),
    ),
  );
}

Future<void> openRoyaTitle(BuildContext context, RoyaTitle title) async {
  if (title.episodes.length == 1) {
    return openPublicVideo(
      context,
      title.name,
      royaVideo(title.episodes.keys.first),
    );
  }
  final viewer = context.read<StorageService>().getActiveViewerId();
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => _Episodes(
        title.name,
        title.cover,
        'maher.rating.$viewer.${title.id}',
        title.episodes.entries.toList(),
        (ctx, entry) => playLibraryEpisode(
          ctx,
          title.id,
          LibrarySeries.all[title.id]!.episodes.indexOf(entry.key),
        ),
        seriesId: title.id,
      ),
    ),
  );
}

Future<void> openArchiveEpisodes(
  BuildContext context,
  FreeTitle title,
  String name,
  Future<void> Function(BuildContext, int) play,
) async {
  final viewer = context.read<StorageService>().getActiveViewerId();
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => _Episodes(
        name,
        title.videos.first.cover,
        'maher.rating.$viewer.${title.videos.first.item}',
        [
          for (final (i, _) in title.videos.indexed)
            MapEntry(i, 'الحلقة ${i + 1}'),
        ],
        (ctx, entry) => play(ctx, entry.key),
        archive: title.videos,
      ),
    ),
  );
}

class _Episodes extends StatefulWidget {
  const _Episodes(
    this.name,
    this.cover,
    this.ratingKey,
    this.entries,
    this.play, {
    super.key,
    this.seriesId,
    this.seasons,
    this.archive,
    this.shahid,
  });
  final int? seriesId;
  final Widget? seasons;
  final String name, cover, ratingKey;
  final List<MapEntry<int, String>> entries;
  final Future<void> Function(BuildContext, MapEntry<int, String>) play;
  final List<ArchiveVideo>? archive;
  final ShahidSeries? shahid;
  @override
  State<_Episodes> createState() => _EpisodesState();
}

class _EpisodesState extends State<_Episodes> {
  List<MapEntry<int, String>> get entries => widget.entries;
  int rating = 0;
  bool saving = false;
  int? checking;

  @override
  void initState() {
    super.initState();
    loadRating();
  }

  Future<void> loadRating() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted && !saving && rating == 0)
      setState(() => rating = prefs.getInt(widget.ratingKey) ?? 0);
  }

  Future<void> rate(int stars) async {
    setState(() => saving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final next = stars == rating ? 0 : stars;
      if (!await prefs.setInt(widget.ratingKey, next))
        throw StateError('rating');
      if (mounted) setState(() => rating = next);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('تعذّر حفظ التقييم')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  // Only provider-published download links. Never save playback streams.
  Future<void> download(int id) async {
    if (checking != null) return;
    setState(() => checking = id);
    String message =
        'لم يوفّر الناشر رابط تنزيل لهذه الحلقة. يمكنك مشاهدتها داخل التطبيق.';
    final client = http.Client();
    try {
      final archive = widget.archive?[id];
      if (archive != null) {
        final uri = Uri.parse(archive.url)
            .replace(queryParameters: {'download': '1'});
        await downloadVideo(context, uri, archive.file);
        return;
      }
      final page = royaVideo(id);
      final response = await client
          .get(page)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) throw const HttpException('Unavailable');
      final links = html
          .parse(response.body)
          .querySelectorAll('a[download][href]');
      for (final link in links) {
        final url = page.resolve(link.attributes['href']!);
        if (url.scheme != 'https' ||
            url.port != 443 ||
            url.userInfo.isNotEmpty ||
            !(url.host == 'roya.tv' || url.host.endsWith('.roya.tv')) ||
            !url.path.toLowerCase().endsWith('.mp4'))
          continue;
        if (!mounted) return;
        await downloadVideo(context, url, 'roya-$id.mp4');
        return;
      }
    } catch (_) {
      message = 'تعذّر تنزيل الحلقة. تحقّق من الاتصال ومساحة الحفظ.';
    } finally {
      client.close();
      if (mounted) setState(() => checking = null);
    }
    if (mounted)
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
  }

  Widget poster(String url) => CachedNetworkImage(
    imageUrl: url,
    fit: BoxFit.cover,
    errorWidget: (_, __, ___) => url == widget.cover
        ? const Center(child: Icon(Icons.movie_outlined))
        : poster(widget.cover),
  );

  Widget card(int index) {
    final item = entries[index];
    final info = episodeDetails[item.key];
    final archive = widget.archive?[index];
    final artwork =
        widget.shahid?.image(index) ??
        archive?.cover ??
        (info == null || info.$3.isEmpty
            ? widget.cover
            : 'https://img.roya.tv/imagechanger/Size02Q40R169/storage/app/public/episodes/${info.$3}');
    final views = info?.$2;
    return Material(
      color: Colors.white.withValues(alpha: .065),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    poster(artwork),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black54],
                        ),
                      ),
                    ),
                    const Center(
                      child: Icon(
                        Icons.play_circle_fill_rounded,
                        color: Colors.white,
                        size: 44,
                        shadows: [Shadow(blurRadius: 10)],
                      ),
                    ),
                    Positioned(
                      bottom: 10,
                      left: 10,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          child: Text(
                            widget.shahid?.duration(index) ??
                                info?.$1 ??
                                archiveDurations[archive?.file] ??
                                '—',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 52, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      views == null
                          ? (archive?.label ?? widget.name)
                          : '$views مشاهدة · رؤيا',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: () => widget.play(context, item),
                autofocus: widget.seriesId == null && index == 0,
                focusColor: Colors.white24,
              ),
            ),
          ),
          if (widget.shahid == null)
            PositionedDirectional(
              end: 4,
              bottom: 6,
              child: IconButton(
                tooltip: archive == null
                    ? 'التحقق من توفر التنزيل الرسمي'
                    : 'تنزيل الحلقة',
                onPressed: checking == null ? () => download(item.key) : null,
                icon: checking == item.key
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        archive == null
                            ? Icons.cloud_queue
                            : Icons.download_outlined,
                      ),
              ),
            ),
        ],
      ),
    );
  }

  Widget overview(int id) {
    final credit = seriesCredits[id];
    final story = seriesBlurbs[id];
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(child: poster(widget.cover)),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0x33090b15),
                    Color(0xdc090b15),
                    Color(0xff090b15),
                  ],
                  stops: [0, .55, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 76, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    widget.name,
                    if (credit?.$1 != null) credit!.$1.toString(),
                  ].join('  ·  '),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (story != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      story,
                      style: const TextStyle(
                        height: 1.55,
                        color: Colors.white,
                        fontSize: 16,
                      ),
                    ),
                  ),
                if (credit != null)
                  Text(
                    'من طاقم العمل  ·  ${credit.$2}',
                    style: const TextStyle(color: Colors.white70, height: 1.5),
                  ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: () => widget.play(context, entries.first),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('تشغيل أول حلقة'),
                    ),
                    SaveSeriesButton(id),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final pad = c.maxWidth > 700 ? 32.0 : 14.0;
            final count = ((c.maxWidth - pad * 2 + 16) / 280).floor().clamp(
              1,
              6,
            );
            final width = (c.maxWidth - pad * 2 - 16 * (count - 1)) / count;
            return CustomScrollView(
              slivers: [
                if (widget.seriesId case final id?)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(pad, 8, pad, 12),
                      child: overview(id),
                    ),
                  ),
                if (widget.seasons case final seasons?)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: pad),
                      child: seasons,
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(pad, 8, pad, 20),
                    child: Wrap(
                      spacing: 24,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${entries.length} حلقة',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              rating == 0
                                  ? 'قيّم المسلسل'
                                  : 'تقييمك $rating من 5',
                            ),
                            for (int i = 1; i <= 5; i++)
                              IconButton(
                                tooltip: '$i من 5',
                                onPressed: saving ? null : () => rate(i),
                                icon: Icon(
                                  i <= rating
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  color: Colors.amber,
                                ),
                              ),
                          ],
                        ),
                        if (widget.shahid != null)
                          const Text(
                            'شاهد · قد يتطلب اشتراكًا بحسب البلد والحلقة',
                            style: TextStyle(fontSize: 12),
                          )
                        else if (widget.archive == null)
                          const Text(
                            'أعداد المشاهدات المتاحة وقت إعداد المكتبة',
                            style: TextStyle(fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(pad, 0, pad, 30),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: count,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 18,
                      mainAxisExtent:
                          width * 9 / 16 +
                          26 +
                          MediaQuery.textScalerOf(context).scale(46),
                    ),
                    itemCount: entries.length,
                    itemBuilder: (_, index) => card(index),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

Future<void> openRoyaHighlights(BuildContext context) async {
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (ctx) => Scaffold(
        appBar: AppBar(
          title: const Text('ملخصات كأس الأردن للناشئين 2026 · رؤيا'),
        ),
        body: SafeArea(
          child: ListView(
            children: [
              for (final entry in royaHighlights.entries)
                ListTile(
                  leading: const Icon(Icons.play_circle_outline),
                  title: Text(entry.value),
                  onTap: () =>
                      openPublicVideo(ctx, entry.value, royaVideo(entry.key)),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
