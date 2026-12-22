// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';

import '../models/league_highlights.dart';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../l10n/l10n.dart';
import '../models/football_clip.dart';
import '../models/sports.dart';
import '../services/sports_db_source.dart';
import 'youtube_playback.dart';
import 'roya_library.dart';
import 'arabic_highlights_screen.dart';

String get footballLabel =>
    L10n.code == 'ar' ? 'ملخصات كرة القدم' : 'Football highlights';

Future<void> showFootballClips(BuildContext context, {SportsGame? game, void Function(BuildContext)? other}) async {
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => ArabicHighlightsScreen(game:game,
      other:other??(ctx)=>showOtherClips(ctx,game:game))));
}

Future<void> showOtherClips(BuildContext context, {SportsGame? game}) async {
  await Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => FootballClips(game: game)));
}

class FootballClips extends StatefulWidget {
  const FootballClips({super.key, this.game});
  final SportsGame? game;
  @override
  State<FootballClips> createState() => _FootballClipsState();
}

class _FootballClipsState extends State<FootballClips> {
  static DateTime get today => DateUtils.dateOnly(DateTime.now().toUtc());
  late DateTime day = widget.game == null
      ? today.subtract(const Duration(days: 1))
      : DateUtils.dateOnly(widget.game!.start.toUtc());
  late int league = widget.game == null ? 4328 : 0;
  Timer? refresh;
  bool loading = false;
  int serial = 0;
  @override
  void initState() {
    super.initState();
    refresh = Timer.periodic(const Duration(minutes: 10), (_) {
      if (mounted &&
          league != 0 &&
          !loading &&
          ModalRoute.of(context)?.isCurrent == true &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed)
        change(0);
    });
  }

  final client = http.Client();
  final cache = <String, List<FootballClip>>{};
  late Future<List<FootballClip>> request = load();
  String get date => day.toIso8601String().substring(0, 10);
  final recent = <int, List<FootballClip>>{};
  bool stale = false;
  Future<List<FootballClip>> load() async {
    final id = ++serial;
    final selected = league;
    stale = false;
    loading = true;
    try {
      if (selected == 0) return await daily();
      final clips = await leagueHighlights(
        selected,
        (path) => SportsDbSource.leagueFeed(client, path),
      );
      if (id == serial) recent[selected] = clips;
      return clips;
    } catch (_) {
      if (id == serial &&
          selected != 0 &&
          recent[selected]?.isNotEmpty == true) {
        stale = true;
        return recent[selected]!;
      }
      rethrow;
    } finally {
      if (id == serial) loading = false;
    }
  }

  Future<List<FootballClip>> daily() async {
    final key = date;
    if (cache.containsKey(key)) return cache[key]!;
    final result = await SportsDbSource.get(
      client,
      SportsDbSource.footballClipsUrl(key),
    );
    if (result.statusCode != 200) throw Exception(result.statusCode);
    return cache[key] = FootballClip.parse(result.body);
  }

  void change(int days) {
    setState(() {
      day = DateTime(day.year, day.month, day.day + days);
      if (days == 0) cache.remove(date);
      request = load();
    });
  }

  @override
  void dispose() {
    refresh?.cancel();
    client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = L10n.code == 'ar';
    final g = widget.game;
    return Scaffold(
      appBar: AppBar(title: Text(footballLabel)),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 52,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                scrollDirection: Axis.horizontal,
                children: [
                  for (final code in [...majorLeagues.keys, 0])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(
                          code == 0
                              ? (ar ? 'حسب التاريخ' : 'By date')
                              : (ar
                                    ? majorLeagues[code]!.$1
                                    : majorLeagues[code]!.$2),
                        ),
                        selected: league == code,
                        onSelected: (_) {
                          if (league == code) return;
                          league = code;
                          change(0);
                        },
                      ),
                    ),
                ],
              ),
            ),
            if (league != 0)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      ar
                          ? 'آخر جولتين · تحديث كل 10 دقائق'
                          : 'Last two rounds · Refresh every 10 min',
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: ar ? 'تحديث' : 'Refresh',
                    onPressed: () => change(0),
                  ),
                ],
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: ar ? 'اليوم السابق' : 'Previous day',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => change(-1),
                  ),
                  Text('$date UTC'),
                  IconButton(
                    tooltip: ar ? 'اليوم التالي' : 'Next day',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: day.isBefore(today) ? () => change(1) : null,
                  ),
                  IconButton(
                    tooltip: ar ? 'تحديث' : 'Refresh',
                    icon: const Icon(Icons.refresh),
                    onPressed: () => change(0),
                  ),
                ],
              ),
            TextButton.icon(
              icon: const Icon(Icons.video_library),
              label: Text(
                ar
                    ? 'ملخصات كأس الأردن للناشئين 2026 · رؤيا'
                    : 'Jordan youth cup 2026 · Roya',
              ),
              onPressed: () => openRoyaHighlights(context),
            ),
            const Text('TheSportsDB · YouTube'),
            Expanded(
              child: FutureBuilder<List<FootballClip>>(
                future: request,
                builder: (ctx, snap) {
                  if (snap.connectionState != ConnectionState.done)
                    return const Center(child: CircularProgressIndicator());
                  if (snap.hasError)
                    return Center(
                      child: TextButton(
                        onPressed: () => change(0),
                        child: Text(
                          ar
                              ? 'تعذر الاتصال. حاول مجددًا'
                              : 'Could not load. Retry',
                        ),
                      ),
                    );
                  final rows = snap.data!;
                  final fromMatch =
                      league == 0 &&
                      g != null &&
                      DateUtils.isSameDay(day, g.start.toUtc());
                  bool matches(FootballClip c) =>
                      g != null &&
                      fromMatch &&
                      c.matches(g.home.name, g.away.name);
                  final ordered = [
                    ...rows.where(matches),
                    ...rows.where((c) => !matches(c)),
                  ];
                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (stale)
                        Text(
                          ar
                              ? 'تعذر التحديث، نعرض آخر نتائج محفوظة'
                              : 'Refresh failed. Showing saved results.',
                        ),
                      if (rows.isEmpty && league != 0)
                        Text(
                          ar
                              ? 'لم ينشر المصدر ملخصات للجولتين بعد'
                              : 'No highlights published yet for these rounds.',
                        ),
                      if (rows.isEmpty && league == 0)
                        Text(
                          ar
                              ? 'لا توجد فيديوهات لهذا اليوم. جرّب اليوم السابق.'
                              : 'No clips today. Try the previous day.',
                        ),
                      if (fromMatch && rows.isNotEmpty && !rows.any(matches))
                        Text(
                          ar
                              ? 'لا يوجد تطابق مؤكد لمباراتك. هذه ملخصات أخرى من اليوم نفسه.'
                              : 'No exact match. Other clips from this day are listed below.',
                        ),
                      for (final clip in ordered)
                        Card(
                          child: ListTile(
                            autofocus: clip == ordered.first,
                            leading: Image.network(
                              'https://i.ytimg.com/vi/${clip.video}/default.jpg',
                              width: 80,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.sports_soccer),
                            ),
                            title: Text(clip.title),
                            subtitle: Text(clip.league),
                            trailing: IconButton(
                              icon: const Icon(Icons.open_in_new),
                              tooltip: ar ? 'فتح في يوتيوب' : 'Open on YouTube',
                              onPressed: () async {
                                try {
                                  if (await launchUrl(
                                    Uri.https('www.youtube.com', '/watch', {
                                      'v': clip.video,
                                    }),
                                    mode: LaunchMode.externalApplication,
                                  ))
                                    return;
                                } catch (_) {}
                                if (context.mounted)
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ar
                                            ? 'تعذر فتح يوتيوب'
                                            : 'Could not open YouTube',
                                      ),
                                    ),
                                  );
                              },
                            ),
                            onTap: () => playYouTubeVideo(
                              context,
                              clip.video,
                              clip.title,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
