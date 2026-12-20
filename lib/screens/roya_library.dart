// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/episode_details.dart';
import '../models/free_catalog.dart';

import 'package:file_selector/file_selector.dart';

import '../models/roya_catalog.dart';
import '../services/storage_service.dart';
import 'public_video.dart';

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
        (ctx, entry) => openPublicVideo(
          ctx,
          '${title.name} · ${entry.value}',
          royaVideo(entry.key),
        ),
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
    this.archive,
  });
  final String name, cover, ratingKey;
  final List<MapEntry<int, String>> entries;
  final Future<void> Function(BuildContext, MapEntry<int, String>) play;
  final List<ArchiveVideo>? archive;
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
        if (!Platform.isWindows) {
          if (!await launchUrl(uri, mode: LaunchMode.externalApplication))
            throw const HttpException('Download');
          return;
        }
        final destination = await getSaveLocation(suggestedName: archive.file);
        if (destination == null) return;
        final response = await client
            .send(http.Request('GET', uri))
            .timeout(const Duration(seconds: 35));
        if (response.statusCode != 200 ||
            (response.headers['content-type'] ?? '').contains('text/')) {
          throw const HttpException('Download unavailable');
        }
        final partial = File(
          '${destination.path}.${DateTime.now().microsecondsSinceEpoch}.part',
        );
        try {
          await response.stream
              .timeout(const Duration(seconds: 60))
              .pipe(partial.openWrite());
          final bytes = await partial.length();
          if (bytes == 0 ||
              (response.contentLength != null &&
                  bytes != response.contentLength))
            throw const HttpException('Incomplete file');
          await partial.rename(destination.path);
        } finally {
          if (await partial.exists()) await partial.delete();
        }
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تم حفظ الحلقة في ${destination.path}')),
          );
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
        if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
        throw const HttpException('Download failed');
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
                            info?.$1 ?? archiveDurations[archive?.file] ?? '—',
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
                autofocus: index == 0,
                focusColor: Colors.white24,
              ),
            ),
          ),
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
                  : const Icon(Icons.download_outlined),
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
                        if (widget.archive == null)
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
