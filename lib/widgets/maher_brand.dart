// SPDX-License-Identifier: GPL-3.0-only
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../utils/alpha_build.dart';

const maherRose = Color(0xffff8099), maherIris = Color(0xffbaa4ff);

class MaherMark extends StatelessWidget {
  const MaherMark({super.key, required this.size});
  final double size;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _MarkPainter());
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 512);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 512, 512),
        const Radius.circular(116),
      ),
      Paint()..color = const Color(0xff090c15),
    );
    canvas.drawPath(
      Path()
        ..moveTo(95, 376)
        ..lineTo(95, 136)
        ..lineTo(212, 264)
        ..lineTo(328, 136)
        ..lineTo(328, 376),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 35
        ..color = maherRose,
    );
    canvas.drawPath(
      Path()
        ..moveTo(372, 192)
        ..lineTo(472, 256)
        ..lineTo(372, 320)
        ..close(),
      Paint()..color = maherIris,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter old) => false;
}

class MaherCorner extends StatelessWidget {
  const MaherCorner({super.key, this.roya = false});
  final bool roya;
  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: LayoutBuilder(
        builder: (_, box) {
          final frame = applyBoxFit(
            BoxFit.contain,
            const Size(16, 9),
            box.biggest,
          ).destination;
          final side = roya
              ? frame.height * .145
              : (frame.height * .077).clamp(28.0, 65.0);
          return Align(
            alignment: Alignment.center,
            child: SizedBox.fromSize(
              size: frame,
              child: Stack(
                children: [
                  Positioned(
                    right: roya ? frame.width * .034 : 12,
                    top: roya ? frame.height * .032 : 12,
                    child: Opacity(
                      opacity: roya ? 1 : .82,
                      child: MaherMark(size: side),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

class MaherWelcome extends StatefulWidget {
  const MaherWelcome({
    super.key,
    required this.greeting,
    required this.pulse,
    required this.status,
  });
  final String greeting;
  final Animation<double> pulse;
  final Widget status;
  @override
  State<MaherWelcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<MaherWelcome> {
  Offset target = Offset.zero;
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final side = (size.shortestSide * .22).clamp(84.0, 260.0);
    final calm = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      onHover: (e) {
        if (!calm)
          setState(
            () => target = (e.localPosition - size.center(Offset.zero)) * .025,
          );
      },
      onExit: (_) => setState(() => target = Offset.zero),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: calm ? 1.0 : 0.0, end: 1.0),
        duration: const Duration(milliseconds: 1150),
        curve: Curves.easeOutCubic,
        builder: (_, t, child) => Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: widget.pulse,
                    builder: (_, logo) {
                      final p = calm ? 0.5 : widget.pulse.value;
                      return Transform.translate(
                        offset: target,
                        child: Transform.scale(
                          scale: .72 + .26 * t + .04 * p,
                          child: Container(
                            padding: EdgeInsets.all(side * .09),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: SweepGradient(
                                transform: GradientRotation(t * math.pi + p),
                                colors: const [
                                  Colors.transparent,
                                  maherRose,
                                  Colors.transparent,
                                  maherIris,
                                  Colors.transparent,
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: maherIris.withValues(
                                    alpha: .17 + .13 * p,
                                  ),
                                  blurRadius: side * .62,
                                  spreadRadius: side * .07,
                                ),
                              ],
                            ),
                            child: DecoratedBox(
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xff0a0b17),
                              ),
                              child: Padding(
                                padding: EdgeInsets.all(side * .12),
                                child: logo,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: MaherMark(size: side),
                  ),
                  SizedBox(height: side * .22),
                  Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(0, 22 * (1 - t)),
                      child: ShaderMask(
                        shaderCallback: (r) => const LinearGradient(
                          colors: [Colors.white, maherRose, maherIris],
                        ).createShader(r),
                        child: Text(
                          kAppDisplayName,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: side * .32,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: side * .12),
                  Text(
                    widget.greeting,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: side * .155,
                    ),
                  ),
                  const SizedBox(height: 24),
                  widget.status,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class KidsLobby extends StatelessWidget {
  const KidsLobby({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff101127),
    appBar: AppBar(title: const Text('برامج الأطفال')),
    body: Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          radius: .85,
          colors: [Color(0xff362754), Color(0xff101127)],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.rocket_launch_rounded,
                color: maherRose,
                size: 84,
              ),
              const SizedBox(height: 16),
              const Text(
                'عالم الأطفال',
                style: TextStyle(
                  fontSize: 32,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'قريبًا على Maher Stream Pro',
                style: TextStyle(color: maherIris, fontSize: 18),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('رجوع'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
