// Анимированные приколы для показа на весь экран телефона
// (через трансляцию экрана — на проектор/телевизор).
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models.dart';
import 'package:flutter/scheduler.dart';

class AnimState {
  final math.Random rnd = math.Random();
  final List<List<double>> p = <List<double>>[]; // частицы: произвольные числа
  double a = 0, b = 0, c = 0, d = 0;
  bool init = false;
}

typedef AnimPaint = void Function(Canvas c, Size s, double t, AnimState st);

class AnimFx {
  final String emoji;
  final String title;
  final Color bg;
  final AnimPaint paint;
  const AnimFx(this.emoji, this.title, this.bg, this.paint);
}

TextPainter _tp(String text, double size, Color color, {FontWeight w = FontWeight.bold}) => TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: size, color: color, fontWeight: w)),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();

void _bg(Canvas c, Size s, Color color) => c.drawRect(Offset.zero & s, Paint()..color = color);

// ---------- Сами анимации ----------

void _static(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, Colors.black);
  const cols = 120;
  final cell = s.width / cols;
  final rows = (s.height / cell).ceil();
  final paint = Paint();
  for (var y = 0; y < rows; y++) {
    for (var x = 0; x < cols; x++) {
      final v = st.rnd.nextInt(256);
      paint.color = Color.fromARGB(255, v, v, v);
      c.drawRect(Rect.fromLTWH(x * cell, y * cell, cell + 0.5, cell + 0.5), paint);
    }
  }
}

void _matrix(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, Colors.black);
  const size = 22.0;
  final cols = (s.width / size).floor();
  if (!st.init) {
    st.init = true;
    for (var i = 0; i < cols; i++) {
      st.p.add([st.rnd.nextDouble() * s.height, 120 + st.rnd.nextDouble() * 280]);
    }
  }
  const chars = 'アイウエオカキクケコ01ПУЛЬТ<>#';
  for (var i = 0; i < st.p.length; i++) {
    final col = st.p[i];
    col[0] += col[1] / 60;
    if (col[0] > s.height + 300) col[0] = -st.rnd.nextDouble() * 300;
    for (var k = 0; k < 14; k++) {
      final y = col[0] - k * size;
      if (y < -size || y > s.height) continue;
      final ch = chars[(i * 7 + k * 3 + (t * 8).floor()) % chars.length];
      final alpha = k == 0 ? 255 : (230 - k * 15).clamp(30, 255).toInt();
      _tp(ch, 18, k == 0 ? Colors.white : Color.fromARGB(alpha, 0, 255, 70)).paint(c, Offset(i * size, y));
    }
  }
}

void _bounce(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, Colors.black);
  final text = _tp('ПУЛЬТ', 64, HSVColor.fromAHSV(1, st.c % 360, 0.9, 1).toColor(), w: FontWeight.w900);
  if (!st.init) {
    st.init = true;
    st.a = s.width / 3;
    st.b = s.height / 3;
    st.p.add([4.0, 3.2]);
  }
  final v = st.p[0];
  st.a += v[0];
  st.b += v[1];
  if (st.a < 0 || st.a + text.width > s.width) {
    v[0] = -v[0];
    st.c += 70;
  }
  if (st.b < 0 || st.b + text.height > s.height) {
    v[1] = -v[1];
    st.c += 70;
  }
  text.paint(c, Offset(st.a, st.b));
}

AnimPaint _crawler(String emoji, Color bg, double size, double speed, {bool jitter = false}) {
  return (c, s, t, st) {
    _bg(c, s, bg);
    if (!st.init) {
      st.init = true;
      st.a = s.width * 0.3;
      st.b = s.height * 0.4;
      st.c = st.rnd.nextDouble() * math.pi * 2;
    }
    if (st.rnd.nextDouble() < 0.03) st.c += (st.rnd.nextDouble() - 0.5) * 2.5;
    final pause = (t % 4) > 3.2;
    if (!pause) {
      st.a += math.cos(st.c) * speed;
      st.b += math.sin(st.c) * speed;
    }
    if (jitter) {
      st.a += (st.rnd.nextDouble() - 0.5) * 6;
      st.b += (st.rnd.nextDouble() - 0.5) * 6;
    }
    if (st.a < 0 || st.a > s.width - size) st.c = math.pi - st.c;
    if (st.b < 0 || st.b > s.height - size) st.c = -st.c;
    st.a = st.a.clamp(0.0, s.width - size).toDouble();
    st.b = st.b.clamp(0.0, s.height - size).toDouble();
    c.save();
    c.translate(st.a + size / 2, st.b + size / 2);
    c.rotate(st.c + math.pi / 2);
    final tp = _tp(emoji, size * 0.8, Colors.white);
    tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
    c.restore();
  };
}

void _snow(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, const Color(0xFF0B1B3A));
  if (!st.init) {
    st.init = true;
    for (var i = 0; i < 160; i++) {
      st.p.add([st.rnd.nextDouble() * s.width, st.rnd.nextDouble() * s.height, 1 + st.rnd.nextDouble() * 4]);
    }
  }
  final paint = Paint()..color = Colors.white;
  for (final f in st.p) {
    f[1] += f[2] * 0.6;
    f[0] += math.sin(t + f[2]) * 0.6;
    if (f[1] > s.height) {
      f[1] = -5;
      f[0] = st.rnd.nextDouble() * s.width;
    }
    c.drawCircle(Offset(f[0], f[1]), f[2], paint);
  }
}

void _fireworks(Canvas c, Size s, double t, AnimState st) {
  c.drawRect(Offset.zero & s, Paint()..color = const Color(0x33000000));
  if (st.p.length < 400 && st.rnd.nextDouble() < 0.04) {
    final x = s.width * (0.15 + st.rnd.nextDouble() * 0.7);
    final y = s.height * (0.15 + st.rnd.nextDouble() * 0.4);
    final hue = st.rnd.nextDouble() * 360;
    for (var i = 0; i < 70; i++) {
      final a = st.rnd.nextDouble() * math.pi * 2;
      final v = 1 + st.rnd.nextDouble() * 5;
      st.p.add([x, y, math.cos(a) * v, math.sin(a) * v, 1.0, hue]);
    }
  }
  final paint = Paint();
  st.p.removeWhere((q) => q[4] <= 0);
  for (final q in st.p) {
    q[0] += q[2];
    q[1] += q[3];
    q[3] += 0.06;
    q[4] -= 0.012;
    paint.color = HSVColor.fromAHSV(q[4].clamp(0.0, 1.0).toDouble(), q[5], 0.8, 1).toColor();
    c.drawCircle(Offset(q[0], q[1]), 3, paint);
  }
}

void _strobe(Canvas c, Size s, double t, AnimState st) {
  const colors = [Colors.red, Colors.green, Colors.blue, Colors.yellow, Colors.purple, Colors.cyan, Colors.white];
  _bg(c, s, colors[(t * 6).floor() % colors.length]);
}

void _loading(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, const Color(0xFF101418));
  final cycle = t % 40;
  final p = cycle < 37 ? math.min(0.99, cycle / 37 * 0.99) : 0.0;
  final title = _tp('Загрузка…', 48, Colors.white);
  title.paint(c, Offset((s.width - title.width) / 2, s.height * 0.35));
  final w = s.width * 0.6;
  final left = (s.width - w) / 2;
  final top = s.height * 0.5;
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(left, top, w, 22), const Radius.circular(11)),
      Paint()..color = const Color(0xFF2A3340));
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(left, top, w * p, 22), const Radius.circular(11)),
      Paint()..color = const Color(0xFF42A5F5));
  final pct = _tp('${(p * 100).floor()}%', 30, Colors.white70, w: FontWeight.normal);
  pct.paint(c, Offset((s.width - pct.width) / 2, top + 40));
}

void _eyes(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, Colors.black);
  final blink = (t % 5) > 4.8;
  final look = Offset(math.sin(t * 0.9) * 40, math.cos(t * 0.6) * 25);
  for (final dx in [-1.0, 1.0]) {
    final center = Offset(s.width / 2 + dx * s.width * 0.16, s.height / 2);
    final r = s.height * 0.22;
    if (blink) {
      c.drawLine(center - Offset(r, 0), center + Offset(r, 0), Paint()
        ..color = Colors.white
        ..strokeWidth = 8);
      continue;
    }
    c.drawOval(Rect.fromCenter(center: center, width: r * 2, height: r * 2.3), Paint()..color = Colors.white);
    c.drawCircle(center + look, r * 0.45, Paint()..color = const Color(0xFF3E2723));
    c.drawCircle(center + look, r * 0.22, Paint()..color = Colors.black);
  }
}

void _bomb(Canvas c, Size s, double t, AnimState st) {
  final cycle = t % 14;
  if (cycle >= 11) {
    final flash = cycle < 11.3;
    _bg(c, s, flash ? Colors.white : const Color(0xFFFF6F00));
    final boom = _tp('БУМ! 💥', 140, Colors.white, w: FontWeight.w900);
    boom.paint(c, Offset((s.width - boom.width) / 2, (s.height - boom.height) / 2));
    return;
  }
  _bg(c, s, cycle > 8 ? const Color(0xFFB71C1C) : const Color(0xFF1A237E));
  final n = _tp('${10 - cycle.floor()}', 260, Colors.white, w: FontWeight.w900);
  n.paint(c, Offset((s.width - n.width) / 2, (s.height - n.height) / 2));
  final b = _tp('💣', 80, Colors.white);
  b.paint(c, Offset(s.width * 0.1, s.height * 0.1));
}

void _rainbow(Canvas c, Size s, double t, AnimState st) {
  final colors = [for (var i = 0; i < 7; i++) HSVColor.fromAHSV(1, (t * 60 + i * 50) % 360, 0.9, 1).toColor()];
  c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight)
            .createShader(Offset.zero & s));
}

void _aquarium(Canvas c, Size s, double t, AnimState st) {
  c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = const LinearGradient(
                colors: [Color(0xFF4FC3F7), Color(0xFF01579B)], begin: Alignment.topCenter, end: Alignment.bottomCenter)
            .createShader(Offset.zero & s));
  if (!st.init) {
    st.init = true;
    for (var i = 0; i < 9; i++) {
      st.p.add([st.rnd.nextDouble() * s.width, s.height * (0.1 + 0.8 * st.rnd.nextDouble()), 1 + st.rnd.nextDouble() * 2.5, (i % 3).toDouble()]);
    }
  }
  const fish = ['🐟', '🐠', '🐡'];
  for (final f in st.p) {
    f[0] += f[2];
    if (f[0] > s.width + 60) f[0] = -80;
    final y = f[1] + math.sin(t * 2 + f[2]) * 10;
    c.save();
    c.translate(f[0], y);
    c.scale(-1, 1);
    _tp(fish[f[3].toInt()], 54, Colors.white).paint(c, Offset.zero);
    c.restore();
  }
  final bubble = Paint()
    ..color = const Color(0x88FFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  for (var i = 0; i < 12; i++) {
    final x = s.width * ((i * 0.137) % 1);
    final y = s.height - ((t * 60 + i * 97) % (s.height + 40));
    c.drawCircle(Offset(x, y), 6 + (i % 3) * 3, bubble);
  }
}

void _ghost(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, Colors.black);
  final cycle = t % 7;
  final alpha = cycle < 3 ? 0.0 : (cycle < 5 ? (cycle - 3) / 2 : (7 - cycle) / 2);
  if (alpha <= 0) return;
  final g = _tp('👻', 220, Color.fromARGB((alpha * 255).round(), 255, 255, 255));
  final x = s.width * (0.2 + 0.5 * ((t / 7).floor() * 0.37 % 1));
  c.saveLayer(Offset.zero & s, Paint()..color = Color.fromARGB((alpha * 255).round(), 255, 255, 255));
  g.paint(c, Offset(x, s.height * 0.2 + math.sin(t * 2) * 20));
  c.restore();
}

void _crack(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, const Color(0xFF0A0A0A));
  final grow = math.min(1.0, (t % 30) / 12);
  final rnd = math.Random(5);
  final cx = s.width * 0.55;
  final cy = s.height * 0.45;
  final paint = Paint()
    ..color = const Color(0xDDFFFFFF)
    ..strokeWidth = 2
    ..style = PaintingStyle.stroke;
  for (var i = 0; i < 18; i++) {
    var a = i / 18 * math.pi * 2;
    var x = cx;
    var y = cy;
    final path = Path()..moveTo(x, y);
    final steps = (12 * grow).floor();
    for (var k = 0; k < steps; k++) {
      a += (rnd.nextDouble() - 0.5) * 0.6;
      final len = 30 + rnd.nextDouble() * 70;
      x += math.cos(a) * len;
      y += math.sin(a) * len;
      path.lineTo(x, y);
    }
    c.drawPath(path, paint);
  }
}

void _fire(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, const Color(0xFF1A0A00));
  for (var i = 0; i < 12; i++) {
    final x = s.width * (i + 0.5) / 12 - 40;
    final h = 0.8 + 0.2 * math.sin(t * 6 + i * 1.7);
    final tp = _tp('🔥', 110 * h, Colors.white);
    tp.paint(c, Offset(x, s.height - tp.height - 10));
  }
}

void _hearts(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, const Color(0xFF2A0A1E));
  for (var i = 0; i < 18; i++) {
    final x = s.width * ((i * 0.173 + 0.05) % 1);
    final y = s.height - ((t * (40 + i * 5) + i * 120) % (s.height + 100));
    _tp(i.isEven ? '❤️' : '💖', 40 + (i % 4) * 10, Colors.white).paint(c, Offset(x, y));
  }
}

void _noSignal(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, Colors.black);
  if (!st.init) {
    st.init = true;
    st.a = 50;
    st.b = 50;
    st.p.add([2.2, 1.7]);
  }
  final box = _tp('Нет сигнала', 44, Colors.white);
  final w = box.width + 60;
  final h = box.height + 40;
  final v = st.p[0];
  st.a += v[0];
  st.b += v[1];
  if (st.a < 0 || st.a + w > s.width) v[0] = -v[0];
  if (st.b < 0 || st.b + h > s.height) v[1] = -v[1];
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(st.a, st.b, w, h), const Radius.circular(12)),
      Paint()..color = const Color(0xFF263238));
  box.paint(c, Offset(st.a + 30, st.b + 20));
}

AnimPaint _floaters(List<String> emojis, Color bg, {int count = 14, double size = 70, bool spin = true}) {
  return (c, s, t, st) {
    _bg(c, s, bg);
    if (!st.init) {
      st.init = true;
      for (var i = 0; i < count; i++) {
        st.p.add([
          st.rnd.nextDouble() * s.width,
          st.rnd.nextDouble() * s.height,
          (st.rnd.nextDouble() - 0.5) * 6,
          (st.rnd.nextDouble() - 0.5) * 6,
          st.rnd.nextDouble() * 6,
          (i % emojis.length).toDouble(),
        ]);
      }
    }
    for (final q in st.p) {
      q[0] += q[2];
      q[1] += q[3];
      if (q[0] < -size) q[0] = s.width;
      if (q[0] > s.width) q[0] = -size;
      if (q[1] < -size) q[1] = s.height;
      if (q[1] > s.height) q[1] = -size;
      c.save();
      c.translate(q[0] + size / 2, q[1] + size / 2);
      if (spin) c.rotate(t * 2 + q[4]);
      final tp = _tp(emojis[q[5].toInt()], size, Colors.white);
      tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
      c.restore();
    }
  };
}

void _pixelsRun(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, const Color(0xFF1565C0));
  if (!st.init) {
    st.init = true;
    for (var i = 0; i < 300; i++) {
      st.p.add([st.rnd.nextDouble() * s.width, st.rnd.nextDouble() * s.height * 0.5, 0, st.rnd.nextDouble() * 3]);
    }
  }
  final colors = [Colors.red, Colors.yellow, Colors.green, Colors.white, Colors.cyan, Colors.purple];
  final paint = Paint();
  for (var i = 0; i < st.p.length; i++) {
    final q = st.p[i];
    if (t > q[3]) {
      q[2] += 0.4;
      q[1] += q[2];
    }
    if (q[1] > s.height - 14) q[1] = s.height - 14;
    paint.color = colors[i % colors.length];
    c.drawRect(Rect.fromLTWH(q[0], q[1], 14, 14), paint);
  }
  final tp = _tp('Пиксели убегают!', 54, Colors.white);
  tp.paint(c, Offset((s.width - tp.width) / 2, 30));
}

void _yawn(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, const Color(0xFF283593));
  final k = 1 + 0.25 * math.sin(t * 1.5);
  final tp = _tp('🥱', 220 * k, Colors.white);
  tp.paint(c, Offset((s.width - tp.width) / 2, (s.height - tp.height) / 2 - 30));
  final z = _tp('Ззз…', 50, Colors.white70);
  z.paint(c, Offset(s.width * 0.7, s.height * 0.2 - (t * 20) % 60));
}

void _fastClock(Canvas c, Size s, double t, AnimState st) {
  _bg(c, s, Colors.white);
  final center = Offset(s.width / 2, s.height / 2);
  final r = s.height * 0.38;
  c.drawCircle(center, r, Paint()
    ..color = Colors.black
    ..style = PaintingStyle.stroke
    ..strokeWidth = 8);
  for (var i = 0; i < 12; i++) {
    final a = i / 12 * math.pi * 2;
    c.drawLine(center + Offset(math.cos(a), math.sin(a)) * r * 0.85, center + Offset(math.cos(a), math.sin(a)) * r,
        Paint()
          ..color = Colors.black
          ..strokeWidth = 5);
  }
  final m = t * 6;
  final h = t * 0.5;
  c.drawLine(center, center + Offset(math.sin(m), -math.cos(m)) * r * 0.85, Paint()
    ..color = Colors.black
    ..strokeWidth = 6);
  c.drawLine(center, center + Offset(math.sin(h), -math.cos(h)) * r * 0.55, Paint()
    ..color = Colors.red
    ..strokeWidth = 10);
  final tp = _tp('Время летит! До конца урока…', 36, Colors.black87);
  tp.paint(c, Offset((s.width - tp.width) / 2, s.height - 60));
}

final List<AnimFx> animations = [
  const AnimFx('📺', 'Помехи (снег на экране)', Color(0xFF424242), _static),
  const AnimFx('📡', 'Нет сигнала (летает)', Color(0xFF263238), _noSignal),
  AnimFx('🪰', 'Муха на экране', const Color(0xFFECEFF1), _crawler('🪰', const Color(0xFFF5F5F5), 60, 3, jitter: true)),
  AnimFx('🕷️', 'Бегающий паук', const Color(0xFF212121), _crawler('🕷️', const Color(0xFF111111), 110, 2.4)),
  AnimFx('🪳', 'Таракан', const Color(0xFFD7CCC8), _crawler('🪳', const Color(0xFFEFEBE9), 80, 4.5)),
  AnimFx('🐜', 'Муравей', const Color(0xFFFFFFFF), _crawler('🐜', const Color(0xFFFFFFFF), 50, 2)),
  const AnimFx('💥', 'Растущая трещина', Color(0xFF263238), _crack),
  const AnimFx('🟩', 'Матрица', Color(0xFF003300), _matrix),
  const AnimFx('💿', 'Прыгающий логотип', Color(0xFF000000), _bounce),
  const AnimFx('⏳', 'Вечная загрузка', Color(0xFF101418), _loading),
  const AnimFx('👀', 'Глаза следят', Color(0xFF000000), _eyes),
  const AnimFx('💣', 'Бомба с таймером', Color(0xFF1A237E), _bomb),
  const AnimFx('👻', 'Привидение', Color(0xFF000000), _ghost),
  const AnimFx('🪩', 'Стробоскоп', Color(0xFF6A1B9A), _strobe),
  const AnimFx('🌈', 'Радуга', Color(0xFFE91E63), _rainbow),
  const AnimFx('❄️', 'Снегопад', Color(0xFF0B1B3A), _snow),
  const AnimFx('🎆', 'Салют', Color(0xFF000000), _fireworks),
  const AnimFx('🐟', 'Аквариум', Color(0xFF0277BD), _aquarium),
  const AnimFx('🔥', 'Камин', Color(0xFF3E1000), _fire),
  const AnimFx('❤️', 'Сердечки', Color(0xFF880E4F), _hearts),
  const AnimFx('🟥', 'Пиксели убегают', Color(0xFF1565C0), _pixelsRun),
  const AnimFx('🥱', 'Проектор зевает', Color(0xFF283593), _yawn),
  const AnimFx('🕰️', 'Время летит', Color(0xFFFFFFFF), _fastClock),
  AnimFx('💨', 'Пук-облака', const Color(0xFF8D6E63), _floaters(['💨', '💩', '🤢'], const Color(0xFFD7CCC8), count: 12, size: 90)),
  AnimFx('🩴', 'Летающие тапки', const Color(0xFF00838F), _floaters(['🩴', '👟', '🧦'], const Color(0xFFB2EBF2))),
  AnimFx('🍕', 'Дождь из пиццы', const Color(0xFFE65100), _floaters(['🍕', '🍔', '🍩', '🌭'], const Color(0xFFFFE0B2))),
  AnimFx('🕺', 'Дискотека смайлов', const Color(0xFF6A1B9A), _floaters(['🕺', '💃', '🪩', '🎶'], const Color(0xFF311B92))),
  AnimFx('🐒', 'Обезьяны захватили экран', const Color(0xFF6D4C41), _floaters(['🐒', '🍌', '🙈', '🙉', '🙊'], const Color(0xFF3E2723), count: 16)),
  AnimFx('👽', 'Нашествие НЛО', const Color(0xFF1B5E20), _floaters(['👽', '🛸', '🌟'], const Color(0xFF000814), spin: false)),
];

/// Виджет, который рисует анимацию.
class AnimView extends StatefulWidget {
  const AnimView({super.key, required this.fx});
  final AnimFx fx;

  @override
  State<AnimView> createState() => _AnimViewState();
}

class _AnimViewState extends State<AnimView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final AnimState _st = AnimState();
  double _t = 0;

  @override
  void initState() {
    super.initState();
    // Ограничение кадров: 30 к/с (20 в режиме экономии) — меньше нагрев и расход батареи.
    final step = Storage.instance.saver ? 1 / 20 : 1 / 30;
    _ticker = createTicker((d) {
      final t = d.inMicroseconds / 1e6;
      if (t - _t >= step) setState(() => _t = t);
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _Painter(widget.fx, _t, _st), size: Size.infinite);
  }
}

class _Painter extends CustomPainter {
  _Painter(this.fx, this.t, this.st);
  final AnimFx fx;
  final double t;
  final AnimState st;

  @override
  void paint(Canvas canvas, Size size) => fx.paint(canvas, size, t, st);

  @override
  bool shouldRepaint(covariant _Painter old) => true;
}
