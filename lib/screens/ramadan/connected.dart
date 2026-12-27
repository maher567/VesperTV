// SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/services.dart';
import '../preview_scene.dart';
import 'reader_art.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:nox_iptv/models/archive_models.dart';
import 'package:nox_iptv/services/archive_api_service.dart';

class ConnectedShelf extends StatefulWidget {
  const ConnectedShelf(
      {super.key,
      required this.port,
      required this.client,
      this.play,
      this.art,
      this.clipLabel = 'فيديو اختبار صامت · ٤ ثوانٍ'});
  final Future<void> Function(ArchiveApiService, ArchiveVideo)? play;
  // Borrowed from ReaderScreen, which also owns the schedule session.
  final http.Client client;
  final ReaderArt? art;
  final int port;
  final String clipLabel;
  @override
  State<ConnectedShelf> createState() => _ConnectedShelfState();
}

class _ConnectedShelfState extends State<ConnectedShelf> {
  late final api = ArchiveApiService(client: widget.client);
  String? selected;
  Future<List<ArchiveMeta>>? load;
  late String base;
  Future<ArchiveMeta>? episodes;
  late ArchiveCatalog catalog;
  final titles = <String, ArchiveMeta>{};
  int skip = 0;
  bool more = false, paging = false, failed = false;
  String? nextFocus;

  void append(List<ArchiveMeta> page) {
    // Count source rows, including overlapping IDs after editorial changes.
    skip += page.length;
    more = page.length == 50;
    for (final row in page) {
      titles.putIfAbsent(row.id, () => row);
    }
  }

  void refresh() {
    setState(() {
      load = null;
      episodes = null;
      nextFocus = null;
      titles.clear();
      skip = 0;
      more = paging = failed = false;
    });
  }

  Future<void> fetchMore(FocusNode button) async {
    final generation = load;
    if (generation == null || paging || !more) return;
    setState(() {
      paging = true;
      failed = false;
    });
    try {
      final page = await api.fetchCatalog(base, catalog, skip: skip);
      if (!mounted || generation != load) return;
      final firstNew =
          page.where((row) => !titles.containsKey(row.id)).firstOrNull;
      setState(() {
        nextFocus = button.hasFocus ? firstNew?.id : null;
        append(page);
        paging = false;
      });
    } catch (_) {
      if (!mounted || generation != load) return;
      setState(() {
        paging = false;
        failed = true;
      });
    }
  }

  Future<List<ArchiveMeta>> fetch() async {
    final source = await api
        .fetchManifest('http://127.0.0.1:${widget.port}/manifest.json');
    base = source.baseUrl;
    catalog = source.catalogs.single;
    final rows = await api.fetchCatalog(base, catalog);
    append(rows);
    if (rows.isNotEmpty && mounted) {
      select(rows.where((row) => row.id == selected).firstOrNull ?? rows.first);
    }
    return rows;
  }

  void select(ArchiveMeta row) {
    selected = row.id;
    episodes = null;
  }

  Future<ArchiveMeta> metadata(ArchiveMeta row) async {
    final full = await api.fetchMeta(base, row.type, row.id);
    if (full == null || full.id != row.id || full.type != ArchiveType.series) {
      throw const FormatException('Unexpected series');
    }
    return full;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ArchiveMeta>>(
      future: load ??= fetch(),
      builder: (context, snapshot) {
        final busy = snapshot.connectionState != ConnectionState.done;
        final rows = busy
            ? const <ArchiveMeta>[]
            : titles.values.toList(growable: false);
        final phone = MediaQuery.sizeOf(context).width < 760;
        final inset = phone ? 16.0 : 44.0;
        final index = rows.indexWhere((row) => row.id == selected);
        return SingleChildScrollView(
            child: Padding(
                padding: EdgeInsets.symmetric(horizontal: inset),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Expanded(
                            child: label('مسلسلات رمضان ٢٠٢٧', phone ? 21 : 30,
                                color: ivory, bold: true)),
                        if (!busy)
                          RemoteTile(
                              id: 'reload',
                              initial: rows.isEmpty,
                              onOpen: (_) => refresh(),
                              child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Row(children: [
                                    const Icon(Icons.refresh, color: rose),
                                    label('تحديث', 16, color: rose, bold: true)
                                  ]))),
                      ]),
                      const SizedBox(height: 12),
                      if (busy)
                        const Center(
                            child: CircularProgressIndicator(color: rose))
                      else if (rows.isEmpty)
                        message(snapshot.hasError)
                      else ...[
                        LayoutBuilder(builder: (context, box) {
                          final count = phone ? 2 : 3;
                          const gap = 14.0;
                          return Wrap(spacing: gap, runSpacing: gap, children: [
                            for (final (i, row) in rows.indexed)
                              SizedBox(
                                  width: phone && rows.length.isOdd && i == 0
                                      ? box.maxWidth
                                      : (box.maxWidth - gap * (count - 1)) /
                                          count,
                                  child: RemoteTile(
                                      key: ValueKey("series-${row.id}"),
                                      id: row.id,
                                      initial: i == index,
                                      focusOnMount: row.id == nextFocus,
                                      onOpen: (_) {
                                        if (selected != row.id) {
                                          setState(() => select(row));
                                        }
                                      },
                                      child: seriesCard(
                                          row,
                                          i,
                                          i == index,
                                          phone,
                                          phone &&
                                              rows.length.isOdd &&
                                              i == 0))),
                          ]);
                        }),
                        if (more)
                          Center(
                              child: RemoteTile(
                                  key: const ValueKey('paging'),
                                  id: 'more',
                                  onOpen: fetchMore,
                                  child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: paging
                                          ? const SizedBox.square(
                                              dimension: 24,
                                              child: CircularProgressIndicator(
                                                  color: rose))
                                          : Text(
                                              failed
                                                  ? 'تعذّر تحميل المزيد · إعادة المحاولة'
                                                  : 'عرض المزيد',
                                              style: const TextStyle(
                                                  color: ivory,
                                                  fontSize: 18))))),
                        const SizedBox(height: 24),
                        label('حلقات  ·  ${rows[index].name}', phone ? 19 : 25,
                            bold: true),
                        const SizedBox(height: 12),
                        FutureBuilder<ArchiveMeta>(
                            key: ValueKey(selected),
                            future: episodes ??= metadata(rows[index]),
                            builder: (context, detail) {
                              if (detail.connectionState !=
                                  ConnectionState.done) {
                                return const Center(
                                    child:
                                        CircularProgressIndicator(color: rose));
                              }
                              final videos = detail.data?.videos;
                              if (videos == null || videos.isEmpty) {
                                return message(detail.hasError);
                              }
                              return Wrap(
                                  spacing: 18,
                                  runSpacing: 12,
                                  children: [
                                    for (final v in videos)
                                      SizedBox(
                                          width: phone ? double.infinity : 380,
                                          child: RemoteTile(
                                              id: v.id,
                                              key: ValueKey("episode-${v.id}"),
                                              onOpen: (node) =>
                                                  details(context, v, node),
                                              child:
                                                  episodeCard(v, index, phone)))
                                  ]);
                            }),
                      ],
                      const SizedBox(height: 32),
                    ])));
      });

  Widget seriesCard(
          ArchiveMeta row, int i, bool current, bool phone, bool hero) =>
      Semantics(
          selected: current,
          child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                  aspectRatio: hero
                      ? 2.5
                      : phone
                          ? 1.45
                          : 1.95,
                  child: Stack(fit: StackFit.expand, children: [
                    CustomPaint(painter: RiverNight(i * 3 % 5)),
                    if (current && widget.art != null)
                      LayoutBuilder(
                          builder: (ctx, box) => ArtTile(
                              widget.art!,
                              row.id,
                              false,
                              (box.maxWidth *
                                      MediaQuery.devicePixelRatioOf(ctx))
                                  .ceil()
                                  .clamp(1, 960))),
                    const DecoratedBox(
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Color(0xf5080b14)],
                                stops: [.32, 1]))),
                    if (current && widget.art != null)
                      PositionedDirectional(
                          end: 10,
                          top: 8,
                          child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: SizedBox(
                                  width: phone ? 36 : 64,
                                  height: phone ? 54 : 96,
                                  child: ArtTile(
                                      widget.art!,
                                      row.id,
                                      true,
                                      ((phone ? 36 : 64) *
                                              MediaQuery.devicePixelRatioOf(
                                                  context))
                                          .ceil()
                                          .clamp(1, 192))))),
                    if (current)
                      const PositionedDirectional(
                          top: 10,
                          start: 10,
                          child: Icon(Icons.check_circle,
                              color: ivory, shadows: [Shadow(blurRadius: 8)])),
                    PositionedDirectional(
                        start: 12,
                        end: 10,
                        bottom: 10,
                        child: label(row.name, phone ? 16 : 25,
                            bold: true, color: current ? ivory : Colors.white))
                  ]))));

  Widget episodeCard(ArchiveVideo v, int index, bool phone) => Container(
      decoration: BoxDecoration(
          color: const Color(0xff171f32),
          borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: Row(children: [
        SizedBox(
            width: phone ? 106 : 164,
            height: phone ? 88 : 108,
            child: Stack(fit: StackFit.expand, children: [
              CustomPaint(painter: RiverNight((2 * index + v.episode) % 5)),
              const Center(
                  child: Icon(Icons.play_circle_fill_rounded,
                      color: Colors.white,
                      size: 34,
                      shadows: [Shadow(blurRadius: 10)]))
            ])),
        Expanded(
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      label(v.title, 18, bold: true),
                      label('الموسم ${v.season}  •  الحلقة ${v.episode}', 14,
                          color: muted)
                    ])))
      ]));

  Widget message(bool error) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Text(
          error
              ? 'تعذّر تحميل الفهرس. اضغط تحديث للمحاولة مجددًا.'
              : 'لا توجد حلقات متاحة حاليًا',
          textAlign: TextAlign.center,
          style: const TextStyle(color: muted)));
  void details(BuildContext context, ArchiveVideo v, FocusNode node) async {
    final play = widget.play;
    final selected = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                key: const Key('episode-details'),
                title: Text(v.title),
                content: play != null
                    ? Text(widget.clipLabel)
                    : const Text(
                        'معاينة بيانات الحلقة فقط. لا يتوفر تشغيل فيديو.'),
                actions: [
                  if (play != null)
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('تشغيل داخل التطبيق')),
                  TextButton(
                      autofocus: true,
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('رجوع'))
                ]));
    if (mounted && selected == true && play != null) {
      await play(api, v);
      // The reader temporarily excludes focus while it opens the clip.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && node.context != null && node.canRequestFocus) {
          node.requestFocus();
        }
      });
    }
  }
}

const ink = Color(0xff080b14),
    rose = Color(0xffff8098),
    muted = Color(0xffb8c2d5),
    ivory = Color(0xffffe6b4);
Text label(String value, double size,
        {Color color = Colors.white, bool bold = false}) =>
    Text(value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
            fontSize: size,
            color: color,
            height: 1.5,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal));

class RemoteTile extends StatefulWidget {
  const RemoteTile(
      {super.key,
      required this.id,
      required this.onOpen,
      required this.child,
      this.focusOnMount = false,
      this.initial = false});
  final String id;
  final ValueChanged<FocusNode> onOpen;
  final Widget child;
  final bool initial, focusOnMount;
  @override
  State<RemoteTile> createState() => _RemoteTileState();
}

class _RemoteTileState extends State<RemoteTile> {
  final node = FocusNode();
  @override
  void initState() {
    super.initState();
    if (widget.focusOnMount) node.requestFocus();
  }

  @override
  void dispose() {
    node.dispose();
    super.dispose();
  }

  bool active = false;
  @override
  Widget build(BuildContext context) => Focus(
      focusNode: node,
      autofocus: widget.initial,
      debugLabel: widget.id,
      onFocusChange: (v) {
        setState(() => active = v);
        if (v) {
          Scrollable.ensureVisible(context,
              alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
        }
      },
      onKeyEvent: (_, e) {
        if (![LogicalKeyboardKey.select, LogicalKeyboardKey.enter]
            .contains(e.logicalKey)) {
          return KeyEventResult.ignored;
        }
        if (e is KeyDownEvent) widget.onOpen(node);
        return KeyEventResult.handled;
      },
      child: Semantics(
          button: true,
          child: GestureDetector(
              key: ValueKey(widget.id),
              onTap: () {
                node.requestFocus();
                widget.onOpen(node);
              },
              child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: active ? Colors.white : Colors.transparent,
                          width: 3)),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: active
                          ? [
                              const BoxShadow(
                                  color: Color(0x66ff8098), blurRadius: 19)
                            ]
                          : []),
                  child: widget.child))));
}
