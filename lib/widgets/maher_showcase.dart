// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../models/roya_catalog.dart';
import '../models/shahid_catalog.dart';
import '../models/sports.dart';
import '../screens/roya_library.dart';
import '../utils/alpha_build.dart';
import 'maher_brand.dart';
import 'world_gallery.dart';

class FeatureSlide {
  const FeatureSlide(
    this.name,
    this.detail,
    this.open, {
    this.seriesId,
    this.image,
    this.art,
    this.pitch = false,
    this.color = maherIris,
    this.action = 'عرض الحلقات',
  });
  final String name, detail, action;
  final int? seriesId;
  final String? image;
  final Widget? art;
  final bool pitch;
  final Color color;
  final VoidCallback open;
}

class MaherShowcase extends StatefulWidget {
  const MaherShowcase(this.slides, {super.key, this.height = 210})
    : assert(slides.length > 0);
  final List<FeatureSlide> slides;
  final double height;

  static MaherShowcase home(BuildContext ctx, double height) {
    final shows = series(ctx, height).slides;
    final width = MediaQuery.sizeOf(ctx).width < 700 ? 960 : 1280;
    final slides = <FeatureSlide>[];
    for (final (i, show) in shows.indexed) {
      slides.add(show);
      if (i.isEven && i ~/ 2 < worldScenes.length) {
        final scene = worldScenes[i ~/ 2];
        slides.add(
          FeatureSlide(
            scene.title,
            'حول العالم  •  صور تفاعلية',
            () => scene.open(ctx),
            image: scene.url(width),
            action: 'عرض بدقة 4K',
            color: const Color(0xff81e6ff),
          ),
        );
      }
    }
    return MaherShowcase(slides, height: height);
  }

  static MaherShowcase series(BuildContext ctx, double height) {
    final shows = {for (final s in freeRoyaSeries) s.id: s};
    return MaherShowcase([
      for (final id in [2015, 1714, 1514, 2091, 1703])
        if (shows[id] case final s?)
          FeatureSlide(
            s.name,
            'رؤيا  •  ${s.episodes.length} حلقة',
            () => openRoyaTitle(ctx, s),
            seriesId: s.id,
            action: "تشغيل أول حلقة",
            image:
                MediaQuery.sizeOf(ctx).width *
                        MediaQuery.devicePixelRatioOf(ctx) >
                    1500
                ? s.cover.replaceFirst('Size02Q40R169', 'Size01Q85R169')
                : s.cover,
          ),
      for (final s in shahidSeries.take(5))
        FeatureSlide(
          s.name,
          'شاهد  •  قد يتطلب اشتراكًا',
          () => openShahidTitle(ctx, s),
          seriesId: s.episodes.first.$1,
          action: "تشغيل أول حلقة",
          image: s.image(0),
          color: maherRose,
        ),
    ], height: height);
  }

  static Widget sports(
    List<SportsGame> games,
    void Function(SportsGame) open,
    VoidCallback clips,
    double height,
  ) {
    const mint = Color(0xff77efc4);
    return MaherShowcase([
      for (final g in games.where((g) => g.league.soccer).take(7))
        FeatureSlide(
          g.title,
          g.statusText,
          () => open(g),
          color: mint,
          pitch: true,
          action: g.state == GameState.post ? 'عرض الملخص' : 'تفاصيل المباراة',
          art: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (side, team) in [g.home, g.away].indexed)
                _CrestEntrance(
                  side: side,
                  child: Padding(
                    padding: const EdgeInsets.all(9),
                    child: team.logoUrl == null
                        ? const Icon(Icons.shield, size: 96, color: mint)
                        : CachedNetworkImage(
                            imageUrl: team.logoUrl!,
                            width: 96,
                            height: 96,
                            errorWidget: (_, __, ___) =>
                                const Icon(Icons.shield, size: 90, color: mint),
                          ),
                  ),
                ),
            ],
          ),
        ),
      FeatureSlide(
        'ملخصات كرة القدم',
        'أحدث مباريات الدوريات',
        clips,
        color: mint,
        pitch: true,
        action: 'شاهد الملخصات',
        art: const Icon(Icons.sports_soccer, size: 130, color: mint),
      ),
    ], height: height);
  }

  @override
  State<MaherShowcase> createState() => _ShowcaseState();
}

class _ShowcaseState extends State<MaherShowcase> {
  int index = 0;
  bool paused = false;
  Timer? timer;
  void step(int n) {
    setState(() => index = (index + n) % widget.slides.length);
    schedule();
  }

  void schedule() {
    timer?.cancel();
    if (paused || widget.slides.length == 1) return;
    timer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      if (TickerMode.valuesOf(context).enabled &&
          !MediaQuery.disableAnimationsOf(context) &&
          ModalRoute.of(context)?.isCurrent != false &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        step(1);
      } else {
        schedule();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    schedule();
  }

  @override
  void didUpdateWidget(MaherShowcase old) {
    super.didUpdateWidget(old);
    if (old.slides.length != widget.slides.length) {
      index = 0;
      schedule();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.slides[index];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(
          builder: (ctx, c) {
            final h = c.maxHeight, w = c.maxWidth;
            final compact = h < 145 || w < 540;
            final pad = math.min(w * .05, 44.0);
            final ink = Color.lerp(const Color(0xff090b16), item.color, .11)!;
            Widget button(IconData icon, String name, VoidCallback fn) =>
                IconButton(
                  tooltip: name,
                  icon: Icon(icon, color: Colors.white),
                  onPressed: fn,
                  iconSize: compact ? 17 : 21,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black45,
                    minimumSize: Size.square(compact ? 30 : 40),
                    padding: const EdgeInsets.all(5),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                );
            return Material(
              color: ink,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 540),
                    layoutBuilder: (current, old) => Stack(
                      fit: StackFit.expand,
                      children: [...old, if (current != null) current],
                    ),
                    child: Stack(
                      key: ValueKey(item.name),
                      fit: StackFit.expand,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: const Alignment(-.55, 0),
                              radius: .75,
                              colors: [item.color.withValues(alpha: .5), ink],
                            ),
                          ),
                        ),
                        if (item.image != null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: SizedBox(
                              width: w * .76,
                              height: h,
                              child: CachedNetworkImage(
                                imageUrl: item.image!,
                                fit: BoxFit.cover,
                                alignment: const Alignment(0, -.25),
                                memCacheWidth:
                                    (w * MediaQuery.devicePixelRatioOf(ctx))
                                        .round()
                                        .clamp(360, 3840),
                                errorWidget: (_, __, ___) =>
                                    const Center(child: MaherMark(size: 70)),
                              ),
                            ),
                          ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                ink.withValues(alpha: .22),
                                ink,
                                ink,
                              ],
                              stops: const [0, .30, .75, 1],
                            ),
                          ),
                        ),
                        if (item.seriesId != null)
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Color(0x99050912)],
                                stops: [.35, 1],
                              ),
                            ),
                          ),
                        if (item.art != null)
                          CustomPaint(
                            painter: _FeatureLines(item.color, item.pitch),
                          ),
                        if (item.art != null)
                          Positioned(
                            left: w * .045,
                            width: w * .39,
                            top: h * (item.pitch ? 0.12 : .19),
                            height: h * (item.pitch ? 0.62 : .48),
                            child: FittedBox(child: item.art),
                          ),
                        Positioned(
                          right: pad,
                          top: h * .08,
                          width: w * .53,
                          height: h * .83,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 2,
                                child: FittedBox(
                                  child: Row(
                                    textDirection: TextDirection.ltr,
                                    children: [
                                      const MaherMark(size: 25),
                                      const SizedBox(width: 8),
                                      Text(
                                        kAppDisplayName,
                                        textDirection: TextDirection.ltr,
                                        style: TextStyle(
                                          fontSize: 15,
                                          color: item.color,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Expanded(
                                flex: 4,
                                child: FittedBox(
                                  child: Text(
                                    item.name,
                                    maxLines: 1,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 50,
                                      height: 1.3,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),
                              if (!compact)
                                Expanded(
                                  flex: 2,
                                  child: FittedBox(
                                    child: Text(
                                      item.detail,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 17,
                                      ),
                                    ),
                                  ),
                                ),
                              const Spacer(),
                              Expanded(
                                flex: 3,
                                child: FittedBox(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: item.color,
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 19,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.play_arrow_rounded,
                                            color: Colors.black,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            item.action,
                                            style: const TextStyle(
                                              color: Colors.black,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Semantics(
                    label: '${item.action} · ${item.name}',
                    button: true,
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        onTap: item.seriesId == null
                            ? item.open
                            : () => playLibraryEpisode(ctx, item.seriesId!, 0),
                        focusColor: Colors.white12,
                        child: GestureDetector(
                          onHorizontalDragEnd: (e) {
                            if ((e.primaryVelocity ?? 0).abs() > 100)
                              step(e.primaryVelocity! > 0 ? 1 : -1);
                          },
                        ),
                      ),
                    ),
                  ),
                  if (item.seriesId case final id?)
                    Positioned(
                      left: 10,
                      top: 6,
                      child: SizedBox(
                        width: math.min(w * .4, 165.0),
                        height: math.min(h * .36, 46.0),
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: Row(
                            children: [
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  backgroundColor: Colors.black54,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: item.open,
                                icon: const Icon(Icons.info_outline, size: 18),
                                label: const Text('التفاصيل'),
                              ),
                              const SizedBox(width: 6),
                              SaveSeriesButton(id),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (widget.slides.length > 1)
                    Positioned(
                      left: 12,
                      bottom: h * .08,
                      child: Row(
                        children: [
                          button(Icons.chevron_right, 'السابق', () => step(-1)),
                          button(
                            paused ? Icons.play_arrow : Icons.pause,
                            paused ? 'متابعة العرض' : 'إيقاف التبديل',
                            () {
                              setState(() => paused = !paused);
                              schedule();
                            },
                          ),
                          button(Icons.chevron_left, 'التالي', () => step(1)),
                        ],
                      ),
                    ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    left: 0,
                    child: LinearProgressIndicator(
                      value: (index + 1) / widget.slides.length,
                      color: item.color,
                      backgroundColor: Colors.white12,
                      minHeight: 3,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// Geometry stays sharp at native display scale without fetching background art.
class _FeatureLines extends CustomPainter {
  const _FeatureLines(this.color, this.pitch);
  final Color color;
  final bool pitch;
  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    canvas.translate(size.width * .24, h * .43);
    canvas.scale(h / 200);
    final lines = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color.withValues(alpha: .28);
    if (pitch) {
      canvas.rotate(-.16);
      canvas.scale(1.45, .94);
      canvas.drawRect(const Rect.fromLTWH(-163, -78, 326, 156), lines);
      canvas.drawLine(const Offset(0, -78), const Offset(0, 78), lines);
      canvas.drawCircle(Offset.zero, 36, lines);
      for (final x in [-163.0, 116.0]) {
        canvas.drawRect(Rect.fromLTWH(x, -50, 47, 100), lines);
        canvas.drawRect(
          Rect.fromLTWH(x == -163 ? x : x + 30, -24, 17, 48),
          lines,
        );
      }
      return;
    }
    canvas.drawCircle(Offset.zero, 77, lines);
    canvas.drawCircle(Offset.zero, 81, lines);
    for (var i = 0; i < 16; i++) {
      canvas.rotate(math.pi / 8);
      final petal = Path()
        ..moveTo(0, -65)
        ..quadraticBezierTo(28, -87, 0, -109)
        ..quadraticBezierTo(-28, -87, 0, -65);
      canvas.drawPath(petal, lines);
      canvas.drawCircle(
        const Offset(0, -121),
        2,
        Paint()..color = color.withValues(alpha: .66),
      );
    }
    for (final x in [-163.0, 163.0]) {
      canvas.drawLine(Offset(x, -112), Offset(x, -30), lines);
      canvas.drawPath(
        Path()
          ..moveTo(x, -30)
          ..lineTo(x + 10, -12)
          ..lineTo(x, 10)
          ..lineTo(x - 10, -12)
          ..close(),
        lines,
      );
      canvas.drawCircle(Offset(x, -11), 3, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_FeatureLines old) =>
      color != old.color || pitch != old.pitch;
}

class _CrestEntrance extends StatelessWidget {
  const _CrestEntrance({required this.side, required this.child});
  final int side;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final sign =
        (Directionality.of(context) == TextDirection.rtl) == (side == 0)
        ? 1.0
        : -1.0;
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 760 + side * 130),
      tween: Tween(begin: 0.0, end: 1.0),
      child: child,
      builder: (_, t, logo) {
        final v = Curves.easeOutBack.transform(
          Interval(side * .13, 1).transform(t),
        );
        return Transform.translate(
          offset: Offset(sign * 56 * (1 - v), 12 * (1 - v)),
          child: Transform.rotate(
            angle: sign * .26 * (1 - v),
            child: Transform.scale(scale: .63 + .37 * v, child: logo),
          ),
        );
      },
    );
  }
}
