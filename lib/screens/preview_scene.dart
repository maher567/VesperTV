import 'dart:math';
import 'package:flutter/material.dart';

// Original procedural riverfront. Coordinates use a 1000 x 560 stage.
class RiverNight extends CustomPainter {
  const RiverNight(this.shot);
  final int shot;
  @override
  bool shouldRepaint(RiverNight oldDelegate) => shot != oldDelegate.shot;

  @override
  void paint(Canvas c, Size size) {
    final rand = Random(42 + shot);
    double r(double n) => rand.nextDouble() * n;
    final scale = max(size.width / 1000, size.height / 560);
    c.save();
    c.clipRect(Offset.zero & size);
    c.translate(
        (size.width - 1000 * scale) / 2, (size.height - 560 * scale) / 2);
    c.scale(scale);
    const sky = Rect.fromLTWH(0, 0, 1000, 560);
    const light = Color(0xffffe6a8);
    const dark = Color(0xff081323);
    final hues = [
      const Color(0xff277793),
      const Color(0xff754566),
      const Color(0xff246674),
      const Color(0xff715182),
      const Color(0xffb45646)
    ];
    final hue = hues[shot];
    final p = Paint();
    void rect(double x, double y, double w, double h, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = color);
    void glow(double x, double y, double radius, Color color) {
      final bounds = Rect.fromCircle(center: Offset(x, y), radius: radius);
      c.drawRect(
          bounds,
          Paint()
            ..shader = RadialGradient(colors: [color, color.withAlpha(0)])
                .createShader(bounds));
    }

    c.drawRect(
        sky,
        Paint()
          ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [dark, hue, const Color(0xffffab73), hue, dark],
              stops: const [0, .43, .65, .705, 1]).createShader(sky));
    for (var i = 0; i < 330; i++) {
      c.drawCircle(Offset(r(1000), r(275)), .3 + r(1.1),
          p..color = Colors.white.withAlpha(70 + r(160).toInt()));
    }
    final moon = [370.0, 690.0, 260.0, 550.0, 360.0][shot];
    glow(moon, 172, 172, light.withAlpha(88));
    final disc = Path()
      ..addOval(Rect.fromCircle(center: Offset(moon, 172), radius: 66));
    final cut = Path()
      ..addOval(Rect.fromCircle(center: Offset(moon + 24, 149), radius: 62));
    c.drawPath(
        shot == 1 || shot == 4
            ? disc
            : Path.combine(PathOperation.difference, disc, cut),
        p..color = light);
    for (var i = 0; i < 8; i++) {
      final x = moon + 58 + r(110), y = 185 + r(68);
      c.drawPath(
          Path()
            ..moveTo(x - 9, y - 4)
            ..lineTo(x, y)
            ..lineTo(x + 10, y - 6)
            ..lineTo(x, y + 3)
            ..close(),
          p..color = dark);
    }
    for (var k = 0; k < 3; k++) {
      final ridge = Path()..moveTo(0, 375);
      for (double x = 0; x <= 1020; x += 20) {
        ridge.lineTo(x, 288 + 22 * k + 17 * sin(x / 66 + k) + r(15));
      }
      c.drawPath(
          ridge
            ..lineTo(1020, 375)
            ..close(),
          p..color = dark.withAlpha(65 + k * 33));
    }
    void city(double x, double y, double s, Color color) {
      c.save();
      c.translate(x, y);
      c.scale(s);
      for (final side in [-1, 1]) {
        final a = side * 92.0;
        rect(a - 8, -153, 16, 153, color);
        rect(a - 5, -200, 10, 54, color);
        for (final h in [-155.0, -185.0]) {
          rect(a - 12, h, 24, 5, color);
          rect(a - 2, h - 11, 4, 8, light);
        }
        c.drawPath(
            Path()
              ..moveTo(a - 7, -200)
              ..lineTo(a, -239)
              ..lineTo(a + 7, -200)
              ..close(),
            p..color = color);
      }
      rect(-78, -68, 156, 68, color);
      c.drawPath(
          Path()
            ..moveTo(-64, -68)
            ..cubicTo(-71, -115, -22, -113, 0, -153)
            ..cubicTo(22, -113, 71, -115, 64, -68)
            ..close(),
          p..color = color);
      rect(-1, -166, 2, 20, color);
      c.drawCircle(const Offset(0, -163), 3, p..color = light);
      for (double a = -60; a <= 60; a += 15) {
        c.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(a, -55, 6, 21), const Radius.circular(4)),
            p..color = light);
        glow(a, -46, 16, Colors.orange.withAlpha(100));
      }
      c.restore();
    }

    city(shot == 2 ? 570 : 192, 375, shot == 2 ? 1.36 : 1, dark);
    city(730, 375, .7, const Color(0xff172338));
    for (double x = 0; x < 1000; x += 14 + r(18)) {
      final h = 13 + r(44);
      rect(x, 377 - h, 35, h, dark);
      for (var j = 0; j < 4; j++) {
        final a = x + r(28), b = 381 - h + r(h - 8);
        rect(a, b, 3, 5, light.withAlpha(180));
        glow(a, b, 11, Colors.amber.withAlpha(110));
      }
    }
    for (var i = 0; i < 1700; i++) {
      final x = r(1000), y = 377 + r(183);
      final gold = (x - moon).abs() < r(106) || (y < 435 && sin(x / 14) > .7);
      rect(
          x,
          y,
          r(27) + 2,
          .6 + r(1.8),
          (gold ? light : Colors.lightBlueAccent)
              .withAlpha((gold ? 145 : 47) * rand.nextInt(3) ~/ 2));
    }
    final boat = shot == 3 ? 420.0 : 540.0;
    c.save();
    c.translate(boat, 462);
    c.scale(shot == 3 ? 1.65 : 1.0);
    c.drawPath(
        Path()
          ..moveTo(-88, -21)
          ..quadraticBezierTo(0, -4, 85, -22)
          ..lineTo(58, 0)
          ..lineTo(-58, 0)
          ..close(),
        p..color = dark);
    rect(-2, -176, 4, 170, dark);
    c.drawPath(
        Path()
          ..moveTo(-5, -165)
          ..quadraticBezierTo(-68, -111, -74, -31)
          ..lineTo(-5, -44)
          ..close(),
        p..color = light.withAlpha(225));
    c.drawPath(
        Path()
          ..moveTo(6, -137)
          ..lineTo(58, -34)
          ..lineTo(6, -44)
          ..close(),
        p..color = light.withAlpha(155));
    glow(29, -24, 26, Colors.orange);
    c.drawCircle(const Offset(29, -24), 4, p..color = light);
    c.restore();
    // Pier arches and hanging lanterns frame the distant skyline.
    for (final dx in [0.0, 1000.0]) {
      c.save();
      c.translate(dx, 0);
      if (dx > 0) c.scale(-1, 1);
      c.drawPath(
          Path()
            ..moveTo(0, 0)
            ..lineTo(256, 0)
            ..quadraticBezierTo(36, 54, 36, 244)
            ..lineTo(36, 560)
            ..lineTo(0, 560)
            ..close(),
          p..color = dark);
      for (final x in [83.0, 141.0]) {
        final y = x == 83 ? 242.0 : 139.0;
        rect(x - 1, 0, 2, y, dark);
        glow(x, y, 69, Colors.orange.withAlpha(170));
        c.drawPath(
            Path()
              ..moveTo(x, y - 43)
              ..lineTo(x - 18, y - 20)
              ..lineTo(x - 13, y + 19)
              ..lineTo(x, y + 34)
              ..lineTo(x + 13, y + 19)
              ..lineTo(x + 18, y - 20)
              ..close(),
            p..color = dark);
        for (double i = -1; i <= 1; i++) {
          rect(x + 7 * i - 2, y - 16, 5, 32, light);
        }
        glow(x, y, 21, Colors.amber.withAlpha(160));
      }
      c.restore();
    }
    c.restore();
  }
}
