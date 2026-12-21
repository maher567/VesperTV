// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/arabic_highlight.dart';
import '../models/sports.dart';
import '../services/arabic_highlights.dart';
import 'youtube_playback.dart';

class ArabicHighlightsScreen extends StatefulWidget {
  const ArabicHighlightsScreen({super.key, this.game, required this.other});
  final SportsGame? game;
  final void Function(BuildContext) other;
  @override
  State<ArabicHighlightsScreen> createState() => _ArabicState();
}

class _ArabicState extends State<ArabicHighlightsScreen> {
  final service = ArabicHighlights();
  final data = <String, List<ArabicHighlight>>{};
  final issues = <String>{};
  int pending = 0;
  String query = '';
  Timer? timer;
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(minutes: 10), (_) {
      if (mounted &&
          ModalRoute.of(context)?.isCurrent == true &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed)
        load(fresh: true);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    service.client.close();
    super.dispose();
  }

  Future<void> load({bool fresh = false}) async {
    if (pending > 0) return;
    final sources = [...broadcasters.keys, 'btolat'];
    setState(() {
      pending = sources.length;
      issues.clear();
    });
    await Future.wait(
      sources.map((source) async {
        try {
          final rows = await service.fetch(source, fresh: fresh);
          if (mounted) data[source] = rows;
        } catch (_) {
          if (mounted) issues.add(source);
        } finally {
          if (mounted) setState(() => pending--);
        }
      }),
    );
  }

  Future<void> open(ArabicHighlight c) async {
    if (c.youtube case final id?) {
      await playYouTubeVideo(context, id, c.title);
      return;
    }
    await external(c.page!);
  }

  Future<void> external(Uri url) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تعذّر فتح صفحة الملخص')));
  }

  Widget tile(ArabicHighlight c) {
    final duration = c.seconds;
    final date = c.published.toLocal();
    final info = [
      c.source,
      '${date.day}/${date.month}/${date.year}',
      if (duration != null)
        '${duration ~/ 60}:${(duration % 60).toString().padLeft(2, "0")}',
      if (c.voice != null) 'تعليق ${c.voice}',
      if (c.views != null) '${c.views} مشاهدة',
    ].join('   ·   ');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => open(c),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              if (c.thumbnail case final thumb?)
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Image.network(
                    thumb,
                    width: MediaQuery.sizeOf(context).width < 550 ? 90 : 172,
                    height: MediaQuery.sizeOf(context).width < 550 ? 56 : 98,
                    fit: BoxFit.cover,
                    cacheWidth: 340,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.sports_soccer),
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(info, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 6),
                    Text(
                      c.youtube != null
                          ? 'تشغيل في التطبيق'
                          : 'فتح صفحة الملخص في المتصفح',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              if (c.youtube case final id?)
                IconButton(
                  tooltip: 'فتح في يوتيوب لاختيار أعلى دقة متاحة',
                  onPressed: () => external(
                    Uri.https('www.youtube.com', '/watch', {'v': id}),
                  ),
                  icon: const Icon(Icons.open_in_new),
                )
              else
                const Icon(Icons.open_in_new),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final entries =
        data.values
            .expand((e) => e)
            .where(
              (e) =>
                  cleanFootball('${e.title} ${e.source}')
                      .contains(cleanFootball(query)),
            )
            .toList()
          ..sort((a, b) {
            if ((a.youtube == null) != (b.youtube == null))
              return a.youtube != null ? -1 : 1;
            return b.published.compareTo(a.published);
          });
    final matches = game == null
        ? <ArabicHighlight>[]
        : entries
              .where(
                (c) => c.matches(game.home.name, game.away.name, game.start),
              )
              .toList();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('ملخصات المباريات بالعربية'),
          actions: [
            IconButton(
              tooltip: 'تحديث',
              onPressed: pending == 0 ? () => load(fresh: true) : null,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (pending > 0) const LinearProgressIndicator(),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => load(fresh: true),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      Wrap(
                        spacing: 16,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 320,
                            child: TextField(
                              onChanged: (s) => setState(() => query = s),
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.search),
                                hintText: 'ابحث باسم الفريق أو القناة',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => widget.other(context),
                            icon: const Icon(Icons.video_library_outlined),
                            label: const Text('مقاطع أخرى وأهداف'),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'لأفضل دقة، افتح إعدادات المشغّل واختر أعلى جودة متاحة. يظهر اسم المعلّق وعدد المشاهدات عند نشرهما.',
                        ),
                      ),
                      if (game != null) ...[
                        Text(
                          game.title,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (matches.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              pending > 0 ? 'جارٍ البحث عن ملخص المباراة…' : 'لم نعثر على ملخص عربي مطابق للفريقين وتاريخ المباراة.',
                            ),
                          ),
                        for (final c in matches) tile(c),
                        const Divider(),
                      ],
                      Text(
                        game == null ? 'أحدث الملخصات' : 'مباريات أخرى',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (issues.isNotEmpty)
                        Text(
                          'تعذّر تحديث ${issues.map((s) => broadcasters[s] ?? "بطولات").join("، ")}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (entries.isEmpty && pending == 0)
                        const Padding(
                          padding: EdgeInsets.all(22),
                          child: Text(
                            'لا توجد ملخصات مطابقة حاليًا. جرّب التحديث أو غيّر البحث.',
                          ),
                        ),
                      for (final c in entries)
                        if (!matches.contains(c)) tile(c),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
