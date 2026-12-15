import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The app's own puja drawings: one two-tone family for categories,
/// festivals and products without a photo. Drawn in code, so they are sharp
/// at any size and take whatever colours the surface needs.
enum PujaGlyph {
  // Categories
  thali,
  marigold,
  incense,
  kalash,
  murti,
  prasad,
  diya,
  bell,
  // Festivals
  jamara,
  lights,
  trishul,
  bangles,
  sunRiver,
  himal,
  colours,
  lotus,
  moon,
  temple;

  /// The drawing for a festival, from its name in English or Nepali. One we
  /// don't know gets the temple.
  static PujaGlyph forFestival(String name) {
    final text = name.toLowerCase();
    bool has(List<String> words) => words.any(text.contains);
    if (has(['dashain', 'dasain', 'durga', 'ghatasthapana', 'दशैं', 'दसैं'])) {
      return jamara;
    }
    if (has(['tihar', 'diwali', 'deepawali', 'laxmi', 'lakshmi', 'तिहार'])) {
      return lights;
    }
    if (has(['shiva', 'mahadev', 'शिव'])) return trishul;
    if (has(['teej', 'तीज'])) return bangles;
    if (has(['sankranti', 'chhath', 'संक्रान्ति', 'छठ'])) return sunRiver;
    if (has(['new year', 'नयाँ वर्ष', 'losar', 'lhosar', 'ल्होसार'])) {
      return himal;
    }
    if (has(['holi', 'fagu', 'phagu', 'होली', 'फागु'])) return colours;
    if (has(['buddha', 'saraswati', 'krishna', 'बुद्ध', 'सरस्वती', 'कृष्ण'])) {
      return lotus;
    }
    if (has(['ekadashi', 'purnima', 'एकादशी', 'पूर्णिमा'])) return moon;
    return temple;
  }
}

class PujaGlyphView extends StatelessWidget {
  final PujaGlyph glyph;
  final double size;

  /// The main shape, and the part that should catch the eye (a flame, a
  /// petal). Both opaque: the shapes overlap.
  final Color color;
  final Color accent;

  const PujaGlyphView(this.glyph,
      {super.key,
      required this.size,
      required this.color,
      required this.accent});

  /// For the coloured festival tiles: cream with a touch of gold.
  const PujaGlyphView.onColour(this.glyph, {super.key, required this.size})
      : color = const Color(0xFFFFF3DC),
        accent = const Color(0xFFF7BE5B);

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
            size: Size.square(size),
            painter: PujaGlyphPainter(glyph, color, accent)),
      );
}

/// Every glyph is drawn on a 48 x 48 grid and scaled to fit.
class PujaGlyphPainter extends CustomPainter {
  final PujaGlyph glyph;
  final Color main;
  final Color accent;

  const PujaGlyphPainter(this.glyph, this.main, this.accent);

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 48);
    _Pen(canvas, main, accent).draw(glyph);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PujaGlyphPainter old) =>
      old.glyph != glyph || old.main != main || old.accent != accent;
}

class _Pen {
  final Canvas c;
  final Color main;
  final Color accent;

  _Pen(this.c, this.main, this.accent);

  void fill(Path p, Color color) => c.drawPath(p, Paint()..color = color);

  void line(Path p, Color color, double width) => c.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round);

  void dot(double x, double y, double r, Color color) =>
      c.drawCircle(Offset(x, y), r, Paint()..color = color);

  void bar(
          double l, double t, double r, double b, double radius, Color color) =>
      c.drawRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(radius)),
          Paint()..color = color);

  void oval(double x, double y, double rx, double ry, Color color) =>
      c.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
          Paint()..color = color);

  /// A flame standing on [bottom], [h] tall.
  void flame(double x, double bottom, double h, Color color) {
    final w = h * 0.36;
    fill(
        Path()
          ..moveTo(x, bottom - h)
          ..cubicTo(x + w * 0.5, bottom - h * 0.68, x + w, bottom - h * 0.5,
              x + w, bottom - h * 0.3)
          ..cubicTo(x + w, bottom - h * 0.08, x + w * 0.5, bottom, x, bottom)
          ..cubicTo(x - w * 0.5, bottom, x - w, bottom - h * 0.08, x - w,
              bottom - h * 0.3)
          ..cubicTo(x - w, bottom - h * 0.5, x - w * 0.5, bottom - h * 0.68, x,
              bottom - h)
          ..close(),
        color);
  }

  /// A pointed petal or leaf from the origin, turned by [turn] radians from
  /// straight up.
  void petal(double x, double y, double length, double width, double turn,
      Color color) {
    c.save();
    c.translate(x, y);
    c.rotate(turn);
    fill(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(
              width, -length * 0.3, width * 0.8, -length * 0.75, 0, -length)
          ..cubicTo(-width * 0.8, -length * 0.75, -width, -length * 0.3, 0, 0)
          ..close(),
        color);
    c.restore();
  }

  void bowl(double top, double bottom, double l, double r, Color color) => fill(
      Path()
        ..moveTo(l, top)
        ..lineTo(r, top)
        ..cubicTo(r - 1, bottom - 3, r - 8, bottom, 24, bottom)
        ..cubicTo(l + 8, bottom, l + 1, bottom - 3, l, top)
        ..close(),
      color);

  void draw(PujaGlyph glyph) {
    switch (glyph) {
      case PujaGlyph.diya:
        _lamp();
      case PujaGlyph.lights:
        // The same lamp, lit for Laxmi puja: rays all round the flame.
        _lamp();
        for (final a in [-1.25, -0.72, 0.72, 1.25]) {
          final dx = math.sin(a), dy = -math.cos(a);
          line(
              Path()
                ..moveTo(24 + dx * 14, 20 + dy * 14)
                ..lineTo(24 + dx * 18.5, 20 + dy * 18.5),
              accent,
              2.2);
        }
      case PujaGlyph.marigold:
        for (var i = 0; i < 12; i++) {
          final a = i * math.pi / 6;
          dot(24 + math.cos(a) * 14.5, 24 + math.sin(a) * 14.5, 5.2, accent);
        }
        dot(24, 24, 14, accent);
        for (var i = 0; i < 9; i++) {
          final a = i * math.pi * 2 / 9 + 0.2;
          dot(24 + math.cos(a) * 8, 24 + math.sin(a) * 8, 3.9, main);
        }
        dot(24, 24, 7.5, main);
        dot(24, 24, 3.4, accent);
      case PujaGlyph.incense:
        for (final (x, y) in [(13.0, 19.0), (24.0, 15.0), (35.0, 19.0)]) {
          line(
              Path()
                ..moveTo(24, 40)
                ..lineTo(x, y),
              main,
              2.6);
          dot(x, y, 2.5, accent);
        }
        line(
            Path()
              ..moveTo(24, 11)
              ..cubicTo(19, 8.5, 29, 6, 24, 2.5),
            accent,
            2);
        bowl(36, 45, 12, 36, main);
        bar(10, 34.5, 38, 38, 1.75, accent);
      case PujaGlyph.kalash:
        // Mango leaves and a coconut on a round-bellied pot.
        petal(24, 19, 18, 4.8, -1.2, accent);
        petal(24, 19, 18, 4.8, 1.2, accent);
        petal(24, 19, 17, 4.8, -0.72, accent);
        petal(24, 19, 17, 4.8, 0.72, accent);
        oval(24, 10.5, 5.4, 7.5, main);
        bar(14, 16.5, 34, 20.5, 2, main);
        bar(18, 19, 30, 25, 1, main);
        oval(24, 33, 15, 11.5, main);
        bar(16, 42, 32, 45.5, 1.75, main);
        line(
            Path()
              ..moveTo(10.5, 31)
              ..quadraticBezierTo(24, 37.5, 37.5, 31),
            accent,
            2.4);
        dot(24, 29, 2, accent);
      case PujaGlyph.murti:
        // A seated figure under a halo arch.
        fill(
            Path()
              ..moveTo(7, 40)
              ..lineTo(7, 22)
              ..arcToPoint(const Offset(41, 22),
                  radius: const Radius.circular(17))
              ..lineTo(41, 40)
              ..close(),
            accent);
        fill(
            Path()
              ..moveTo(24, 8)
              ..lineTo(28.6, 15)
              ..lineTo(19.4, 15)
              ..close(),
            main);
        dot(24, 18, 4.7, main);
        fill(
            Path()
              ..moveTo(24, 22)
              ..cubicTo(31, 22, 32.5, 27, 32, 33)
              ..lineTo(16, 33)
              ..cubicTo(15.5, 27, 17, 22, 24, 22)
              ..close(),
            main);
        oval(24, 35.5, 14, 4.6, main);
        bar(4, 40, 44, 45, 2, main);
      case PujaGlyph.prasad:
        // Laddus in a bowl.
        dot(15.5, 21.5, 6.6, accent);
        dot(32.5, 21.5, 6.6, accent);
        dot(24, 13.5, 6.9, accent);
        dot(24, 22.5, 6.6, accent);
        dot(22, 12, 1.2, main);
        dot(26, 14.5, 1.2, main);
        dot(14, 20, 1.1, main);
        dot(33.5, 20, 1.1, main);
        bowl(26, 42, 5, 43, main);
        bar(3, 24.5, 45, 28.5, 2, main);
        bar(17, 41, 31, 44.5, 1.75, main);
      case PujaGlyph.thali:
        // A tray carrying a small kalash, a lamp and sweets.
        oval(12.5, 27.5, 6, 5.5, main);
        bar(8, 19, 17, 21.6, 1.3, main);
        bar(10, 20.5, 15, 24, 0.5, main);
        oval(12.5, 15.5, 2.7, 3.7, accent);
        flame(24.5, 23.5, 14, accent);
        fill(
            Path()
              ..moveTo(18.5, 24.5)
              ..lineTo(30.5, 24.5)
              ..quadraticBezierTo(29.5, 32, 24.5, 32)
              ..quadraticBezierTo(19.5, 32, 18.5, 24.5)
              ..close(),
            main);
        dot(34.2, 29, 3.5, accent);
        dot(40, 29, 3.5, accent);
        dot(37.1, 23.8, 3.5, accent);
        bar(2, 32.5, 46, 36.5, 2, main);
        fill(
            Path()
              ..moveTo(8, 38)
              ..lineTo(40, 38)
              ..quadraticBezierTo(36, 43, 29, 43)
              ..lineTo(19, 43)
              ..quadraticBezierTo(12, 43, 8, 38)
              ..close(),
            main);
      case PujaGlyph.bell:
        line(
            Path()
              ..addOval(
                  Rect.fromCircle(center: const Offset(24, 7.5), radius: 3.8)),
            accent,
            2.6);
        bar(21.5, 11, 26.5, 16, 1, main);
        fill(
            Path()
              ..moveTo(24, 14)
              ..cubicTo(34, 14, 34, 25, 35.5, 32)
              ..cubicTo(36, 34.5, 38, 35.5, 39, 37)
              ..lineTo(9, 37)
              ..cubicTo(10, 35.5, 12, 34.5, 12.5, 32)
              ..cubicTo(14, 25, 14, 14, 24, 14)
              ..close(),
            main);
        line(
            Path()
              ..moveTo(14.5, 29.5)
              ..lineTo(33.5, 29.5),
            accent,
            2.2);
        dot(24, 41, 3.6, accent);
      case PujaGlyph.jamara:
        // Barley shoots for Dashain, in the pot they are grown in.
        for (final (x, y, bend) in [
          (6.0, 15.0, -5.0),
          (12.5, 8.0, -4.0),
          (19.0, 4.5, -2.0),
          (29.0, 4.5, 2.0),
          (35.5, 8.0, 4.0),
          (42.0, 15.0, 5.0),
        ]) {
          final root = 24 + (x - 24) * 0.42;
          line(
              Path()
                ..moveTo(root, 31)
                ..quadraticBezierTo(root + bend * 0.2, 18, x, y),
              accent,
              2.8);
        }
        line(
            Path()
              ..moveTo(24, 31)
              ..lineTo(24, 7),
            accent,
            2.8);
        bar(8, 28, 40, 33, 2.2, main);
        fill(
            Path()
              ..moveTo(11, 34.5)
              ..lineTo(37, 34.5)
              ..lineTo(33.5, 45)
              ..lineTo(14.5, 45)
              ..close(),
            main);
        dot(24, 39.6, 2.6, accent);
      case PujaGlyph.trishul:
        // Trident, damaru and the crescent moon.
        line(
            Path()
              ..moveTo(21, 46)
              ..lineTo(21, 18),
            main,
            3);
        line(
            Path()
              ..moveTo(9.5, 11)
              ..cubicTo(8, 22, 14, 25, 21, 25)
              ..cubicTo(28, 25, 34, 22, 32.5, 11),
            main,
            3);
        petal(21, 22, 20, 4.4, 0, main);
        petal(9.6, 14, 10, 3, -0.06, main);
        petal(32.4, 14, 10, 3, 0.06, main);
        fill(
            Path()
              ..moveTo(12.5, 30)
              ..lineTo(21, 34)
              ..lineTo(29.5, 30)
              ..lineTo(29.5, 40)
              ..lineTo(21, 36)
              ..lineTo(12.5, 40)
              ..close(),
            accent);
        _crescent(41, 8.5, 5.6);
      case PujaGlyph.bangles:
        for (final (x, y, color) in [
          (17.0, 20.0, main),
          (31.0, 20.0, accent),
          (24.0, 31.0, main),
        ]) {
          line(
              Path()
                ..addOval(Rect.fromCircle(center: Offset(x, y), radius: 12.2)),
              color,
              3.4);
        }
        for (var i = 0; i < 10; i++) {
          final a = i * math.pi / 5;
          dot(24 + math.cos(a) * 12.2, 31 + math.sin(a) * 12.2, 1.1, accent);
        }
      case PujaGlyph.sunRiver:
        // The winter sun over the river, for a holy dip.
        _sun(24, 16, 8);
        for (final (y, color) in [(34.0, main), (40.0, main), (46.0, accent)]) {
          final p = Path()..moveTo(4, y);
          for (var x = 4.0; x < 44; x += 10) {
            p.quadraticBezierTo(x + 2.5, y - 3.4, x + 5, y);
            p.quadraticBezierTo(x + 7.5, y + 3.4, x + 10, y);
          }
          line(p, color, 2.6);
        }
      case PujaGlyph.himal:
        _sun(33, 14, 6.2);
        fill(
            Path()
              ..moveTo(1, 43)
              ..lineTo(17, 15)
              ..lineTo(25.5, 29)
              ..lineTo(31, 21.5)
              ..lineTo(47, 43)
              ..close(),
            main);
        fill(
            Path()
              ..moveTo(17, 15)
              ..lineTo(22, 23.2)
              ..lineTo(18.8, 22)
              ..lineTo(16.6, 25.2)
              ..lineTo(14.6, 22.2)
              ..lineTo(12, 23.7)
              ..close(),
            accent);
      case PujaGlyph.colours:
        // A heap of abir, with powder flying.
        fill(
            Path()
              ..moveTo(9, 29)
              ..cubicTo(17, 27, 19, 14, 24, 14)
              ..cubicTo(29, 14, 31, 27, 39, 29)
              ..close(),
            accent);
        for (final (x, y, r, color) in [
          (10.0, 14.0, 2.6, main),
          (16.0, 7.0, 1.8, accent),
          (25.0, 6.0, 2.4, main),
          (34.0, 8.0, 2.0, accent),
          (40.0, 16.0, 2.8, main),
          (6.0, 22.0, 1.6, accent),
          (43.0, 24.0, 1.6, accent),
        ]) {
          dot(x, y, r, color);
        }
        bowl(30, 44, 6, 42, main);
        bar(4, 27.5, 44, 31.5, 2, main);
      case PujaGlyph.lotus:
        petal(24, 37, 21, 7, -1.12, accent);
        petal(24, 37, 21, 7, 1.12, accent);
        petal(24, 37, 25, 7.5, -0.58, main);
        petal(24, 37, 25, 7.5, 0.58, main);
        petal(24, 37, 29, 8, 0, accent);
        line(
            Path()
              ..moveTo(9, 41.5)
              ..quadraticBezierTo(24, 47, 39, 41.5),
            main,
            2.6);
      case PujaGlyph.moon:
        _crescent(22, 24, 16);
        _star(38, 13, 5);
        _star(41, 30, 3);
      case PujaGlyph.temple:
        // A pagoda: three roofs, each wider than the last.
        line(
            Path()
              ..moveTo(24, 3)
              ..lineTo(24, 9),
            accent,
            2.4);
        dot(24, 3.6, 2, accent);
        bar(19.5, 14, 28.5, 22, 0, accent);
        bar(16, 24, 32, 32, 0, accent);
        bar(12, 34, 36, 42, 0, accent);
        _roof(8, 16, 9);
        _roof(17.5, 25.5, 14.5);
        _roof(27.5, 35.5, 20);
        fill(
            Path()
              ..moveTo(20.5, 42)
              ..lineTo(20.5, 39)
              ..arcToPoint(const Offset(27.5, 39),
                  radius: const Radius.circular(3.5))
              ..lineTo(27.5, 42)
              ..close(),
            main);
        bar(6, 41.5, 42, 45.5, 1.5, main);
    }
  }

  void _lamp() {
    flame(24, 28, 22, accent);
    flame(24, 27, 10, main);
    // The lamp has a pinched lip on each side.
    fill(
        Path()
          ..moveTo(3, 26)
          ..quadraticBezierTo(24, 34, 45, 26)
          ..cubicTo(44, 37, 35, 43, 24, 43)
          ..cubicTo(13, 43, 4, 37, 3, 26)
          ..close(),
        main);
    line(
        Path()
          ..moveTo(11, 35)
          ..quadraticBezierTo(24, 41, 37, 35),
        accent,
        1.8);
  }

  void _sun(double x, double y, double r) {
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      line(
          Path()
            ..moveTo(x + math.cos(a) * (r + 2.6), y + math.sin(a) * (r + 2.6))
            ..lineTo(x + math.cos(a) * (r + 5.6), y + math.sin(a) * (r + 5.6)),
          accent,
          2);
    }
    dot(x, y, r, accent);
  }

  void _crescent(double x, double y, double r) => fill(
      Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r)),
          Path()
            ..addOval(Rect.fromCircle(
                center: Offset(x + r * 0.5, y - r * 0.28), radius: r * 0.86))),
      accent);

  void _star(double x, double y, double r) {
    final p = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 - math.pi / 2;
      final d = i.isEven ? r : r * 0.38;
      final o = Offset(x + math.cos(a) * d, y + math.sin(a) * d);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    fill(p..close(), main);
  }

  /// A sloping roof with upturned corners.
  void _roof(double top, double bottom, double half) => fill(
      Path()
        ..moveTo(24 - half * 0.34, top)
        ..lineTo(24 + half * 0.34, top)
        ..quadraticBezierTo(
            24 + half * 0.6, bottom - 2, 24 + half, bottom - 2.4)
        ..lineTo(24 + half * 0.94, bottom)
        ..lineTo(24 - half * 0.94, bottom)
        ..lineTo(24 - half, bottom - 2.4)
        ..quadraticBezierTo(24 - half * 0.6, bottom - 2, 24 - half * 0.34, top)
        ..close(),
      main);
}
