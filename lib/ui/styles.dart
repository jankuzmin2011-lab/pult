// Стили оформления: цвета + обои с рисунками. Все рисунки свои (без чужих логотипов и персонажей).
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'kit.dart';

enum Doodle { heart, bow, star, petal, cross, planet, bubble, fish, pixel, wrench, crate, skull, candy, ears, dot, bolt }

enum WallExtra { none, synthGrid, matrix, stripes, stars, split }

class StyleDef {
  const StyleDef({
    required this.name,
    required this.dark,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.surface3,
    required this.text,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.brand,
    required this.grad,
    required this.ink,
    required this.doodles,
    this.extra = WallExtra.none,
    this.mono = false,
  });

  final String name;
  final bool dark;
  final Color bg;
  final Color surface;
  final Color surface2;
  final Color surface3;
  final Color text;
  final Color muted;
  final Color faint;
  final Color accent;
  final Color brand;
  final List<Color> grad;
  final Color ink;
  final List<Doodle> doodles;
  final WallExtra extra;
  final bool mono;
}

/// Номер «Ультра хакера» — при нём открывается секретная вкладка.
const int kUltraStyle = 7;

/// Названия всех стилей по порядку (0–2 — встроенные).
List<String> get styleNames => ['Премиум', 'Строгий', 'Хакер', for (final s in kStyles) s.name];

const List<StyleDef> kStyles = [
  // 3
  StyleDef(
    name: 'Фембой',
    dark: false,
    bg: Color(0xFFFFE4F2),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFFFF0F7),
    surface3: Color(0xFFF7DDEB),
    text: Color(0xFF3A1F3D),
    muted: Color(0xFF8C6A8F),
    faint: Color(0xFFD2B6D4),
    accent: Color(0xFFD6338A),
    brand: Color(0xFFFF6FB5),
    grad: [Color(0xFFFFD1EA), Color(0xFFE9D9FF), Color(0xFFCDE8FF)],
    ink: Color(0x38FF5FAE),
    doodles: [Doodle.heart, Doodle.bow, Doodle.star, Doodle.ears],
  ),
  // 4
  StyleDef(
    name: 'Красные vs Синие',
    dark: true,
    bg: Color(0xFF2A211C),
    surface: Color(0xFF2E2620),
    surface2: Color(0xFF3A3029),
    surface3: Color(0xFF4A3D33),
    text: Color(0xFFF4E8D2),
    muted: Color(0xFFC2AC8C),
    faint: Color(0xFF7D6A55),
    accent: Color(0xFFF0B43C),
    brand: Color(0xFFF0B43C),
    grad: [Color(0xFFB8383B), Color(0xFF5B3A2E), Color(0xFF4F7EA0)],
    ink: Color(0x24F4E8D2),
    doodles: [Doodle.wrench, Doodle.crate, Doodle.star],
    extra: WallExtra.split,
  ),
  // 5
  StyleDef(
    name: 'Спецназ',
    dark: true,
    bg: Color(0xFF161812),
    surface: Color(0xFF1D2018),
    surface2: Color(0xFF262A1F),
    surface3: Color(0xFF323729),
    text: Color(0xFFEDE7D2),
    muted: Color(0xFFA09D86),
    faint: Color(0xFF5E5C4C),
    accent: Color(0xFFE9B44C),
    brand: Color(0xFFE9B44C),
    grad: [Color(0xFF3A3A28), Color(0xFF22241A), Color(0xFF121410)],
    ink: Color(0x22E9B44C),
    doodles: [Doodle.cross, Doodle.dot, Doodle.crate],
  ),
  // 6
  StyleDef(
    name: 'Аниме',
    dark: true,
    bg: Color(0xFF221433),
    surface: Color(0xFF2A1A3E),
    surface2: Color(0xFF35224D),
    surface3: Color(0xFF442D60),
    text: Color(0xFFFFF0F8),
    muted: Color(0xFFCBA9D8),
    faint: Color(0xFF7B5F8C),
    accent: Color(0xFFFF8FC7),
    brand: Color(0xFFFF8FC7),
    grad: [Color(0xFF241445), Color(0xFF6B2F7A), Color(0xFFF26B8A)],
    ink: Color(0x40FFC1DD),
    doodles: [Doodle.petal, Doodle.petal, Doodle.star, Doodle.heart],
  ),
  // 7 — Ультра хакер
  StyleDef(
    name: 'Ультра хакер',
    dark: true,
    bg: Color(0xFF000000),
    surface: Color(0xFF110405),
    surface2: Color(0xFF1C0709),
    surface3: Color(0xFF2A0B0E),
    text: Color(0xFFFFD9DB),
    muted: Color(0xFFC0575C),
    faint: Color(0xFF6A2125),
    accent: Color(0xFFFF2A3D),
    brand: Color(0xFFFF2A3D),
    grad: [Color(0xFF1A0003), Color(0xFF000000)],
    ink: Color(0x30FF2A3D),
    doodles: [Doodle.skull, Doodle.bolt],
    extra: WallExtra.matrix,
    mono: true,
  ),
  // 8
  StyleDef(
    name: 'Космос',
    dark: true,
    bg: Color(0xFF050B1F),
    surface: Color(0xFF0D1633),
    surface2: Color(0xFF142046),
    surface3: Color(0xFF1D2C5C),
    text: Color(0xFFEAF0FF),
    muted: Color(0xFF8E9CC8),
    faint: Color(0xFF3F4C7A),
    accent: Color(0xFF7AA2FF),
    brand: Color(0xFF7AA2FF),
    grad: [Color(0xFF0B1E4A), Color(0xFF060C22), Color(0xFF02040C)],
    ink: Color(0x2EBFD0FF),
    doodles: [Doodle.planet, Doodle.star, Doodle.dot],
    extra: WallExtra.stars,
  ),
  // 9
  StyleDef(
    name: 'Синтвейв',
    dark: true,
    bg: Color(0xFF14002E),
    surface: Color(0xFF1E0640),
    surface2: Color(0xFF2A0B55),
    surface3: Color(0xFF3A136E),
    text: Color(0xFFFFE9FF),
    muted: Color(0xFFC79BE0),
    faint: Color(0xFF6E3F8F),
    accent: Color(0xFF00E5FF),
    brand: Color(0xFFFF2E88),
    grad: [Color(0xFF14002E), Color(0xFF3D0A5C), Color(0xFFB0236E)],
    ink: Color(0x5500E5FF),
    doodles: [Doodle.dot],
    extra: WallExtra.synthGrid,
  ),
  // 10
  StyleDef(
    name: 'Океан',
    dark: true,
    bg: Color(0xFF032D40),
    surface: Color(0xFF07384F),
    surface2: Color(0xFF0B4560),
    surface3: Color(0xFF115573),
    text: Color(0xFFE6FBFF),
    muted: Color(0xFF8CC6D6),
    faint: Color(0xFF3F7F94),
    accent: Color(0xFF3FE0D0),
    brand: Color(0xFF3FE0D0),
    grad: [Color(0xFF0A6E8A), Color(0xFF043E57), Color(0xFF021C29)],
    ink: Color(0x33BFF6FF),
    doodles: [Doodle.bubble, Doodle.fish, Doodle.bubble],
  ),
  // 11
  StyleDef(
    name: 'Конфеты',
    dark: false,
    bg: Color(0xFFFFF1F7),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFFFF4FA),
    surface3: Color(0xFFFFE0EE),
    text: Color(0xFF3D2333),
    muted: Color(0xFF946B80),
    faint: Color(0xFFD9B8C8),
    accent: Color(0xFFE0457F),
    brand: Color(0xFFFF5FA2),
    grad: [Color(0xFFFFF1F7), Color(0xFFFFE3F0), Color(0xFFE6F7FF)],
    ink: Color(0x33FF5FA2),
    doodles: [Doodle.candy, Doodle.star, Doodle.heart],
    extra: WallExtra.stripes,
  ),
  // 12
  StyleDef(
    name: 'Пиксели',
    dark: true,
    bg: Color(0xFF1A1C2C),
    surface: Color(0xFF242638),
    surface2: Color(0xFF2E3047),
    surface3: Color(0xFF3B3D58),
    text: Color(0xFFF4F4F4),
    muted: Color(0xFF9EA3C0),
    faint: Color(0xFF545874),
    accent: Color(0xFFA7F070),
    brand: Color(0xFFFFCD75),
    grad: [Color(0xFF29366F), Color(0xFF1A1C2C)],
    ink: Color(0x40FFCD75),
    doodles: [Doodle.pixel, Doodle.dot],
    mono: true,
  ),
  // 13
  StyleDef(
    name: 'Белый',
    dark: false,
    bg: Color(0xFFFFFFFF),
    surface: Color(0xFFF4F4F6),
    surface2: Color(0xFFECECF0),
    surface3: Color(0xFFE2E2E8),
    text: Color(0xFF111114),
    muted: Color(0xFF6C6C72),
    faint: Color(0xFFB0B0B6),
    accent: Color(0xFF111114),
    brand: Color(0xFF111114),
    grad: [Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
    ink: Color(0x00000000),
    doodles: [],
  ),
];

/// Порядок стилей в выборе (белый — сразу после фирменного).
const List<int> kStyleOrder = [0, 13, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];

/// Обои с рисунками для стиля.
class DoodleWallPainter extends CustomPainter {
  const DoodleWallPainter(this.s);
  final StyleDef s;

  @override
  void paint(Canvas c, Size size) {
    final rect = Offset.zero & size;
    if (s.extra == WallExtra.split) {
      // две команды: красная и синяя, по диагонали
      c.drawRect(rect, Paint()..color = s.grad.first);
      final path = Path()
        ..moveTo(size.width, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..lineTo(0, size.height * 0.62)
        ..lineTo(size.width, size.height * 0.28)
        ..close();
      c.drawPath(path, Paint()..color = s.grad.last);
      c.drawRect(rect, Paint()..color = const Color(0x55000000));
    } else {
      c.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: s.grad,
          ).createShader(rect),
      );
    }
    final rnd = math.Random(11);
    switch (s.extra) {
      case WallExtra.stripes:
        final p = Paint()..color = const Color(0x18FF8CC6);
        for (var x = -size.height; x < size.width; x += 70) {
          final path = Path()
            ..moveTo(x, 0)
            ..lineTo(x + 30, 0)
            ..lineTo(x + 30 + size.height, size.height)
            ..lineTo(x + size.height, size.height)
            ..close();
          c.drawPath(path, p);
        }
      case WallExtra.stars:
        for (var i = 0; i < 160; i++) {
          c.drawCircle(
            Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
            rnd.nextDouble() * 1.6 + 0.3,
            Paint()..color = Color.fromARGB(60 + rnd.nextInt(150), 255, 255, 255),
          );
        }
      case WallExtra.synthGrid:
        _synth(c, size);
      case WallExtra.matrix:
        _matrix(c, size, s.accent);
      default:
        break;
    }
    _doodles(c, size);
  }

  void _synth(Canvas c, Size size) {
    final horizon = size.height * 0.58;
    final sun = Offset(size.width / 2, horizon - size.width * 0.05);
    final r = size.width * 0.32;
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, size.width, horizon));
    c.drawCircle(
      sun,
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFE066), Color(0xFFFF2E88)],
        ).createShader(Rect.fromCircle(center: sun, radius: r)),
    );
    for (var i = 0; i < 6; i++) {
      final y = sun.dy + r * (0.15 + i * 0.15);
      c.drawRect(Rect.fromLTWH(0, y, size.width, 3.0 + i * 1.6), Paint()..color = s.grad[1]);
    }
    c.restore();
    c.drawRect(Rect.fromLTWH(0, horizon, size.width, size.height - horizon), Paint()..color = const Color(0xFF14002E));
    final g = Paint()
      ..color = s.accent.withAlpha(120)
      ..strokeWidth = 1.5;
    for (var i = -12; i <= 12; i++) {
      c.drawLine(Offset(size.width / 2 + i * 14, horizon), Offset(size.width / 2 + i * size.width * 0.18, size.height), g);
    }
    var y = horizon;
    var step = 6.0;
    while (y < size.height) {
      c.drawLine(Offset(0, y), Offset(size.width, y), g);
      y += step;
      step *= 1.28;
    }
  }

  void _matrix(Canvas c, Size size, Color color) {
    const chars = '01アイウエオカキクケコサシスセソ<>/{}[]#\$';
    final rnd = math.Random(5);
    for (var x = 4.0; x < size.width; x += 18) {
      final len = 6 + rnd.nextInt(26);
      final b = StringBuffer();
      for (var i = 0; i < len; i++) {
        b.writeln(chars[rnd.nextInt(chars.length)]);
      }
      final tp = TextPainter(
        text: TextSpan(
          text: b.toString(),
          style: TextStyle(fontFamily: 'monospace', fontSize: 14, height: 1.15, color: color.withAlpha(18 + rnd.nextInt(40))),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(x, rnd.nextDouble() * size.height * 0.8 - 100));
    }
  }

  void _doodles(Canvas c, Size size) {
    if (s.doodles.isEmpty) return;
    final line = Paint()
      ..color = s.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = s.ink;
    final rnd = math.Random(7);
    const cell = 104.0;
    var row = 0;
    for (var y = -cell / 2; y < size.height + cell; y += cell, row++) {
      for (var x = -cell / 2 + (row.isOdd ? cell / 2 : 0); x < size.width + cell; x += cell) {
        c.save();
        c.translate(x + rnd.nextDouble() * 30 - 15, y + rnd.nextDouble() * 30 - 15);
        c.rotate((rnd.nextDouble() - 0.5) * 0.9);
        _one(c, s.doodles[rnd.nextInt(s.doodles.length)], line, fill);
        c.restore();
      }
    }
  }

  void _one(Canvas c, Doodle d, Paint line, Paint fill) {
    switch (d) {
      case Doodle.heart:
        c.drawCircle(const Offset(-5, -3), 5.5, fill);
        c.drawCircle(const Offset(5, -3), 5.5, fill);
        c.drawPath(
            Path()
              ..moveTo(-10.5, -1)
              ..lineTo(10.5, -1)
              ..lineTo(0, 12)
              ..close(),
            fill);
      case Doodle.bow:
        c.drawPath(
            Path()
              ..moveTo(0, 0)
              ..lineTo(-15, -9)
              ..lineTo(-15, 9)
              ..close(),
            fill);
        c.drawPath(
            Path()
              ..moveTo(0, 0)
              ..lineTo(15, -9)
              ..lineTo(15, 9)
              ..close(),
            fill);
        c.drawCircle(Offset.zero, 4, fill);
      case Doodle.star:
        final p = Path();
        for (var i = 0; i < 10; i++) {
          final r = i.isEven ? 11.0 : 4.5;
          final a = -math.pi / 2 + i * math.pi / 5;
          final o = Offset(math.cos(a) * r, math.sin(a) * r);
          if (i == 0) {
            p.moveTo(o.dx, o.dy);
          } else {
            p.lineTo(o.dx, o.dy);
          }
        }
        c.drawPath(p..close(), fill);
      case Doodle.petal:
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: 11, height: 19), fill);
      case Doodle.cross:
        c.drawCircle(Offset.zero, 11, line);
        c.drawLine(const Offset(-17, 0), const Offset(-6, 0), line);
        c.drawLine(const Offset(6, 0), const Offset(17, 0), line);
        c.drawLine(const Offset(0, -17), const Offset(0, -6), line);
        c.drawLine(const Offset(0, 6), const Offset(0, 17), line);
      case Doodle.planet:
        c.drawCircle(Offset.zero, 9, fill);
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: 34, height: 10), line);
      case Doodle.bubble:
        c.drawCircle(Offset.zero, 9, line);
        c.drawCircle(const Offset(10, -12), 4, line);
      case Doodle.fish:
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: 24, height: 13), fill);
        c.drawPath(
            Path()
              ..moveTo(10, 0)
              ..lineTo(20, -7)
              ..lineTo(20, 7)
              ..close(),
            fill);
      case Doodle.pixel:
        const px = [
          [0, 1, 0, 1, 0],
          [1, 1, 1, 1, 1],
          [1, 1, 1, 1, 1],
          [0, 1, 1, 1, 0],
          [0, 0, 1, 0, 0],
        ];
        for (var yy = 0; yy < 5; yy++) {
          for (var xx = 0; xx < 5; xx++) {
            if (px[yy][xx] == 1) c.drawRect(Rect.fromLTWH(-10 + xx * 4.0, -10 + yy * 4.0, 4, 4), fill);
          }
        }
      case Doodle.wrench:
        c.drawLine(const Offset(-12, 12), const Offset(4, -4), line..strokeWidth = 5);
        line.strokeWidth = 3;
        c.drawCircle(const Offset(8, -8), 6, line);
      case Doodle.crate:
        c.drawRect(Rect.fromCenter(center: Offset.zero, width: 22, height: 22), line);
        c.drawLine(const Offset(-11, -11), const Offset(11, 11), line);
        c.drawLine(const Offset(11, -11), const Offset(-11, 11), line);
      case Doodle.skull:
        c.drawCircle(const Offset(0, -2), 10, line);
        c.drawCircle(const Offset(-4, -3), 2.6, fill);
        c.drawCircle(const Offset(4, -3), 2.6, fill);
        c.drawLine(const Offset(-5, 9), const Offset(-5, 13), line);
        c.drawLine(const Offset(0, 9), const Offset(0, 13), line);
        c.drawLine(const Offset(5, 9), const Offset(5, 13), line);
      case Doodle.candy:
        c.drawCircle(Offset.zero, 7, fill);
        c.drawPath(
            Path()
              ..moveTo(-6, 0)
              ..lineTo(-15, -6)
              ..lineTo(-15, 6)
              ..close(),
            fill);
        c.drawPath(
            Path()
              ..moveTo(6, 0)
              ..lineTo(15, -6)
              ..lineTo(15, 6)
              ..close(),
            fill);
      case Doodle.ears:
        c.drawPath(
            Path()
              ..moveTo(-14, 6)
              ..lineTo(-9, -10)
              ..lineTo(-3, 2),
            line);
        c.drawPath(
            Path()
              ..moveTo(14, 6)
              ..lineTo(9, -10)
              ..lineTo(3, 2),
            line);
      case Doodle.dot:
        c.drawCircle(Offset.zero, 2.2, fill);
      case Doodle.bolt:
        c.drawPath(
            Path()
              ..moveTo(3, -14)
              ..lineTo(-6, 2)
              ..lineTo(1, 2)
              ..lineTo(-3, 14)
              ..lineTo(7, -3)
              ..lineTo(0, -3)
              ..close(),
            fill);
    }
  }

  @override
  bool shouldRepaint(covariant DoodleWallPainter old) => old.s != s;
}

/// Выбор стиля: ряд мини-обоев.
class StylePicker extends StatelessWidget {
  const StylePicker({super.key, required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final names = styleNames;
    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: kStyleOrder.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, k) {
          final i = kStyleOrder[k];
          final sel = i == value;
          return Pressable(
            onTap: () => onChanged(i),
            scale: 0.94,
            child: Column(
              children: [
                Container(
                  width: 74,
                  height: 98,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(Pal.r(16)),
                    border: Border.all(color: sel ? Pal.accentLight : Pal.line, width: sel ? 3 : 1),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(Pal.r(sel ? 13 : 15)),
                    child: FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: 74 * 2.6,
                        height: 98 * 2.6,
                        child: CustomPaint(painter: wallpaperFor(i, Pal.dark)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: 80,
                  child: Text(
                    names[i],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, fontWeight: sel ? FontWeight.w700 : FontWeight.w500, color: Pal.text),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
