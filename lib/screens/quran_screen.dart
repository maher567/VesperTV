// SPDX-License-Identifier: GPL-3.0-only
import '../widgets/maher_showcase.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/quran_catalog.dart';
import '../services/quran_audio.dart';
import '../services/public_download.dart';
import '../services/storage_service.dart';

const _gold = Color(0xffefd098),
    _mint = Color(0xff82e2c1),
    _muted = Color(0xffadbfbb);
const _colors = [
  Color(0xff176251),
  Color(0xff234963),
  Color(0xff543d5e),
  Color(0xff595031),
  Color(0xff1a5362),
  Color(0xff643f43),
  Color(0xff315944),
  Color(0xff353c68),
];

String _size(int n) => n >= 1000000000
    ? '${(n / 1e9).toStringAsFixed(2)} GB'
    : '${(n / 1e6).toStringAsFixed(1)} MB';
String _clock(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, "0")}';
String _normalize(String s) => s
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll(RegExp('[ً-ْ]'), '')
    .replaceAll('ة', 'ه')
    .replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}')
    .replaceFirst(RegExp(r'^سور[هة]\s+'), '')
    .trim();

class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key, this.phoneBar});
  final Widget? phoneBar;
  @override
  State<QuranScreen> createState() => _QuranState();
}

class _QuranState extends State<QuranScreen> {
  int reader = 0, number = 1, filter = 0;
  bool started = false, continuous = true;
  late final audio = QuranAudio(_advance);
  final search = TextEditingController(), readers = ScrollController();
  final saved = <String>{}, favorites = <String>{};
  SharedPreferences? prefs;
  late final String key;
  Directory? root;
  int? downloading;
  int? downloadReader;
  String progress = '';
  http.Client? client;
  bool cancel = false;
  Recitation get rec => recitations[reader];
  String _id(Recitation r, int n) => '${r.id}-$n';
  File _file(Recitation r, int n) => File('${root!.path}/${_id(r, n)}.mp3');
  bool _saved(Recitation r, int n) => saved.contains(_id(r, n));
  @override
  void initState() {
    super.initState();
    key = 'quran.${context.read<StorageService>().getActiveViewerId()}';
    _load();
  }

  Future<void> _load() async {
    try {
      prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      if (!started) {
        final id = prefs?.getInt('$key.reader');
        reader = math.max(0, recitations.indexWhere((r) => r.id == id));
        number = (prefs?.getInt('$key.surah') ?? 1).clamp(1, 114);
      }
      favorites.addAll(prefs?.getStringList('$key.favorites') ?? []);
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && readers.hasClients)
          readers.jumpTo(
            math.min(reader * 220.0, readers.position.maxScrollExtent),
          );
      });
    } catch (_) {}
    try {
      final dir = await getApplicationSupportDirectory();
      final folder = await Directory('${dir.path}/quran')
          .create(recursive: true);
      final files = await folder
          .list()
          .where((e) => e is File && e.path.endsWith('.mp3'))
          .toList();
      if (!mounted) return;
      setState(() {
        root = folder;
        saved.addAll(
          files.map((e) => e.uri.pathSegments.last.split('.').first),
        );
      });
    } catch (_) {
      _notice('تعذّر فتح مجلد التنزيلات. يمكنك الاستماع عبر الإنترنت.');
    }
  }

  void _notice(String message) {
    if (mounted)
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _remember() {
    prefs?.setInt('$key.reader', rec.id);
    prefs?.setInt('$key.surah', number);
  }

  void _play(int n) {
    if (n < 1 || n > 114) return;
    setState(() {
      number = n;
      started = true;
    });
    _remember();
    final local = _saved(rec, n) && _file(rec, n).existsSync();
    unawaited(audio.open(local ? _file(rec, n).uri : rec.audio(n)));
  }

  void _advance() {
    if (!mounted) return;
    if (continuous &&
        number < 114 &&
        (filter != 2 || _saved(rec, number + 1))) {
      _play(number + 1);
    } else {
      setState(() => started = false);
    }
  }

  void _choose(int i) {
    if (i == reader) return;
    final resume = started && (audio.playing || audio.loading);
    setState(() {
      reader = i;
      started = false;
    });
    _remember();
    if (resume) {
      _play(number);
    } else {
      audio.stop();
    }
  }

  void _favorite(int n) {
    setState(() {
      if (!favorites.remove('$n')) favorites.add('$n');
    });
    prefs?.setStringList('$key.favorites', favorites.toList());
  }

  Future<void> _download([int? single]) async {
    if (client != null || root == null) return;
    final r = rec;
    final queue = [
      for (int n = 1; n <= 114; n++)
        if ((single == null || single == n) && !_saved(r, n)) n,
    ];
    if (queue.isEmpty) {
      _notice('تم التنزيل مسبقًا');
      return;
    }
    if (single == null) {
      final bytes = queue.fold<int>(0, (sum, n) => sum + r.sizes[n - 1]);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('تنزيل مصحف ${r.reader}'),
          content: Text(
            '${r.riwaya}\n${queue.length} سورة · نحو ${_size(bytes)}\n\nسيتم تنزيل السور بالتتابع. أبقِ الصفحة مفتوحة، ويمكنك التوقف واستئناف التنزيل لاحقًا.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('بدء التنزيل'),
            ),
          ],
        ),
      );
      if (!mounted || ok != true || client != null) return;
    }
    final httpClient = http.Client();
    cancel = false;
    setState(() {
      client = httpClient;
      downloadReader = r.id;
    });
    try {
      for (final (index, n) in queue.indexed) {
        if (cancel || !mounted) return;
        setState(() {
          downloading = n;
          progress = '${r.reader} · ${surahs[n - 1].$1}';
        });
        await savePublicMedia(httpClient, r.audio(n), _file(r, n), (
          bytes,
          total,
        ) {
          if (!mounted || cancel) return;
          final percent = (bytes * 100 / (total ?? r.sizes[n - 1]))
              .floor()
              .clamp(0, 100);
          setState(
            () => progress =
                '${r.reader} · ${surahs[n - 1].$1} · $percent%  (${index + 1}/${queue.length})',
          );
        }, audio: true);
        if (mounted) setState(() => saved.add(_id(r, n)));
      }
      _notice('اكتمل التنزيل. ستعمل السور المحفوظة دون إنترنت.');
    } catch (_) {
      if (!cancel)
        _notice(
          'تعذّر إكمال التنزيل. تحقّق من الشبكة ومساحة التخزين ثم استأنف التنزيل.',
        );
    } finally {
      httpClient.close();
      if (mounted)
        setState(() {
          client = null;
          downloadReader = downloading = null;
          progress = '';
        });
    }
  }

  @override
  void dispose() {
    cancel = true;
    client?.close();
    audio.dispose();
    readers.dispose();
    search.dispose();
    super.dispose();
  }

  Widget _reader(int i) {
    final r = recitations[i];
    final selected = reader == i;
    return SizedBox(
      width: 210,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [_colors[i], const Color(0xff101f24)],
            ),
            border: Border.all(
              width: selected ? 2 : 1,
              color: selected ? _gold : Colors.white12,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _choose(i),
            child: Stack(
              children: [
                const Positioned(
                  left: -34,
                  top: -36,
                  child: CustomPaint(
                    size: Size.square(142),
                    painter: _Rosette(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            selected
                                ? Icons.check_circle
                                : Icons.menu_book_rounded,
                            color: _gold,
                          ),
                          const Spacer(),
                          const Text(
                            '١١٤ سورة',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        r.reader,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r.riwaya,
                        style: const TextStyle(color: _gold, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _surah(int n) {
    final active = n == number;
    final (name, meccan) = surahs[n - 1];
    final local = _saved(rec, n);
    final busy = downloadReader == rec.id && downloading == n;
    return Material(
      color: active ? const Color(0xff164438) : const Color(0xff142629),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: active ? _mint : Colors.white10),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _play(n),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 14, 4),
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    CustomPaint(
                      painter: const _Rosette(strong: true),
                      child: SizedBox.square(
                        dimension: 52,
                        child: Center(
                          child: Text(
                            '$n',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _gold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${meccan ? "مكية" : "مدنية"} · ${_size(rec.sizes[n - 1])}',
                            style: const TextStyle(fontSize: 12, color: _muted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      active && started
                          ? Icons.graphic_eq
                          : Icons.play_circle_outline,
                      size: 30,
                      color: _mint,
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  IconButton(
                    tooltip: 'المفضلة',
                    icon: Icon(
                      favorites.contains('$n')
                          ? Icons.favorite
                          : Icons.favorite_border,
                      color: favorites.contains('$n') ? _gold : _muted,
                      size: 20,
                    ),
                    onPressed: () => _favorite(n),
                  ),
                  const Spacer(),
                  if (local)
                    const Text(
                      'محفوظة',
                      style: TextStyle(color: _mint, fontSize: 12),
                    ),
                  IconButton(
                    tooltip: local ? 'متاحة دون إنترنت' : 'تنزيل السورة',
                    onPressed: client == null && !local && root != null
                        ? () => _download(n)
                        : null,
                    icon: busy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            local
                                ? Icons.offline_pin_outlined
                                : Icons.download_rounded,
                            color: local ? _mint : _muted,
                            size: 21,
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _player() => Material(
    color: const Color(0xff102122),
    child: SafeArea(
      top: false,
      child: AnimatedBuilder(
        animation: audio,
        builder: (ctx, _) {
          final end = math.max(1, audio.duration.inMilliseconds);
          final controls = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'السورة السابقة',
                onPressed: number > 1 ? () => _play(number - 1) : null,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: Colors.black,
                ),
                tooltip: audio.playing ? 'إيقاف مؤقت' : 'تشغيل',
                onPressed: () {
                  if (!started || audio.failed || audio.loading) {
                    _play(number);
                  } else {
                    audio.toggle();
                  }
                },
                icon: Icon(
                  audio.failed
                      ? Icons.refresh
                      : audio.playing
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                ),
              ),
              IconButton(
                tooltip: 'السورة التالية',
                onPressed: number < 114 ? () => _play(number + 1) : null,
                icon: const Icon(Icons.skip_next_rounded),
              ),
              IconButton(
                tooltip: 'تشغيل متتابع',
                onPressed: () => setState(() => continuous = !continuous),
                icon: Icon(
                  Icons.playlist_play,
                  color: continuous ? _mint : _muted,
                ),
              ),
            ],
          );
          final caption = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'سورة ${surahs[number - 1].$1} · ${rec.reader}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                audio.failed
                    ? 'تعذّر التشغيل · اضغط لإعادة المحاولة'
                    : audio.loading
                    ? 'جارٍ الاتصال…'
                    : rec.riwaya,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: audio.failed ? Colors.orange : _muted,
                  fontSize: 12,
                ),
              ),
            ],
          );
          final narrow = MediaQuery.sizeOf(context).width < 540;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: caption),
                    if (!narrow) controls,
                  ],
                ),
                if (narrow) controls,
                if (started)
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: [
                        Text(_clock(audio.position)),
                        Expanded(
                          child: Slider(
                            activeColor: _mint,
                            max: end.toDouble(),
                            value: audio.position.inMilliseconds
                                .clamp(0, end)
                                .toDouble(),
                            onChanged: end <= 1
                                ? null
                                : (v) => audio.seek(
                                    Duration(milliseconds: v.round()),
                                  ),
                          ),
                        ),
                        Text(_clock(audio.duration)),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final q = _normalize(search.text);
    final list = [
      for (int n = 1; n <= 114; n++)
        if ((filter == 0 ||
                filter == 1 && favorites.contains('$n') ||
                filter == 2 && _saved(rec, n)) &&
            (_normalize(surahs[n - 1].$1).contains(q) || '$n' == q))
          n,
    ];
    final count = List.generate(
      114,
      (i) => i + 1,
    ).where((n) => _saved(rec, n)).length;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Theme(
        data: ThemeData.dark(useMaterial3: true).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: _mint,
            secondary: _gold,
            surface: Color(0xff142629),
          ),
        ),
        child: Scaffold(
          backgroundColor: const Color(0xff091719),
          appBar: AppBar(
            backgroundColor: const Color(0xff091719),
            title: const Text('القرآن الكريم'),
            actions: [
              IconButton(
                tooltip: 'مصدر التلاوات',
                onPressed: () => _notice(
                  'التلاوات من MP3Quran.net • تُحفظ التنزيلات داخل التطبيق على هذا الجهاز.',
                ),
                icon: const Icon(Icons.info_outline),
              ),
            ],
          ),
          bottomNavigationBar: widget.phoneBar == null
              ? _player()
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  MediaQuery.removePadding(context: context, removeBottom: true, child: _player()),
                  widget.phoneBar!,
                ]),
          body: SafeArea(
            bottom: false,
            child: CustomScrollView(
              slivers: [
                if(q.isEmpty && filter==0)
                  SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(18,6,18,14),
                    child:MaherShowcase([
                      for(final n in [1,18,36,55,67])
                        FeatureSlide('سورة ${surahs[n-1].$1}',rec.reader,()=>_play(n),
                          action:'استمع الآن',color:_gold,
                          art:const Icon(Icons.menu_book_rounded,size:140,color:_gold)),
                    ],height:(MediaQuery.sizeOf(context).height*.25).clamp(150.0,280.0)))),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'اختر المصحف',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                                color: _gold,
                              ),
                            ),
                            const Spacer(),
                            for (final direction in [-1, 1])
                              IconButton(
                                tooltip: direction < 0 ? 'السابق' : 'المزيد',
                                onPressed: () {
                                  final pos = readers.position;
                                  readers.animateTo(
                                    (pos.pixels + direction * 220).clamp(
                                      0.0,
                                      pos.maxScrollExtent,
                                    ),
                                    duration: const Duration(milliseconds: 260),
                                    curve: Curves.easeOut,
                                  );
                                },
                                icon: Icon(
                                  direction < 0
                                      ? Icons.chevron_right
                                      : Icons.chevron_left,
                                  textDirection: TextDirection.ltr,
                                ),
                              ),
                          ],
                        ),
                        SizedBox(
                          height: 134,
                          child: ListView.separated(
                            controller: readers,
                            scrollDirection: Axis.horizontal,
                            itemCount: recitations.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 10),
                            itemBuilder: (_, i) => _reader(i),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            SizedBox(
                              width: 245,
                              child: TextField(
                                controller: search,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  isDense: true,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  hintText: 'اسم السورة أو رقمها',
                                  prefixIcon: const Icon(Icons.search),
                                  suffixIcon: q.isEmpty
                                      ? null
                                      : IconButton(
                                          onPressed: () =>
                                              setState(search.clear),
                                          icon: const Icon(Icons.close),
                                        ),
                                ),
                              ),
                            ),
                            for (final (i, label) in [
                              'السور',
                              'المفضلة',
                              'التنزيلات ($count)',
                            ].indexed)
                              ChoiceChip(
                                label: Text(label),
                                selected: i == filter,
                                onSelected: (_) => setState(() => filter = i),
                              ),
                            if (client == null)
                              OutlinedButton.icon(
                                onPressed: root == null || count == 114
                                    ? null
                                    : () => _download(),
                                icon: const Icon(Icons.download_rounded),
                                label: Text(
                                  count == 114
                                      ? 'المصحف محفوظ'
                                      : count == 0
                                      ? 'تنزيل المصحف · ${_size(rec.bytes)}'
                                      : 'تنزيل الباقي',
                                ),
                              ),
                          ],
                        ),
                        if (client != null)
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  progress,
                                  style: const TextStyle(color: _gold),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  cancel = true;
                                  client?.close();
                                },
                                child: const Text('إيقاف مؤقت'),
                              ),
                            ],
                          ),
                        if (list.isEmpty)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(26),
                              child: Text('لا توجد سور مطابقة لهذا الاختيار'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount:
                          ((MediaQuery.sizeOf(context).width - 24) / 256)
                              .floor()
                              .clamp(1, 7),
                      mainAxisExtent:
                          94 + MediaQuery.textScalerOf(context).scale(44),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                    ),
                    itemCount: list.length,
                    itemBuilder: (_, i) => _surah(list[i]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Rosette extends CustomPainter {
  const _Rosette({this.strong = false});
  final bool strong;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strong ? 1.2 : 1.6
      ..color = _gold.withValues(alpha: strong ? 0.85 : 0.22);
    canvas.translate(size.width / 2, size.height / 2);
    final radius = size.shortestSide * .48;
    for (int i = 0; i < 4; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: radius * 1.43,
            height: radius * 1.43,
          ),
          Radius.circular(radius * .1),
        ),
        paint,
      );
      canvas.rotate(math.pi / 8);
    }
    canvas.drawCircle(Offset.zero, radius * .65, paint);
  }

  @override
  bool shouldRepaint(_Rosette old) => old.strong != strong;
}
