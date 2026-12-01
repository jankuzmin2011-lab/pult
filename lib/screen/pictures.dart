// Рисует картинки для показа на экране (текст, приколы) и готовит фото.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

const double _w = 1920;
const double _h = 1080;

class Prank {
  final String emoji;
  final String text;
  final String small;
  final Color bg;
  final Color fg;
  final double? progress;
  const Prank(this.emoji, this.text, this.bg,
      {this.small = '', this.fg = Colors.white, this.progress});
}

const List<Prank> pranks = [
  Prank('🍕', 'Ужин готов!', Color(0xFFE65100), small: 'Все на кухню'),
  Prank('😴', 'Пора спать', Color(0xFF1A237E), small: 'Телевизор устал'),
  Prank('🎉', 'С днём рождения!', Color(0xFF6A1B9A)),
  Prank('⚙️', 'Обновление системы…', Color(0xFF0D47A1),
      small: 'Не выключайте устройство. Осталось примерно 4 часа', progress: 0.03),
  Prank('👻', 'БУ!', Color(0xFF000000)),
  Prank('📵', 'Уберите телефоны', Color(0xFFB71C1C)),
  Prank('🤫', 'Тихо!', Color(0xFF263238)),
  Prank('🐱', 'Мяу', Color(0xFFF9A825), fg: Colors.black),
  Prank('🔋', 'Батарейка пульта села', Color(0xFF33691E), small: 'Шутка 😄'),
  Prank('🏆', 'Ты лучший!', Color(0xFF00695C)),
  Prank('⏰', 'Перемена!', Color(0xFF4527A0)),
  Prank('❓', 'Кто взял пульт?', Color(0xFF37474F)),
  Prank('🍦', 'Кто хочет мороженое?', Color(0xFFAD1457)),
  Prank('🧹', 'Пора убираться!', Color(0xFF5D4037)),
  Prank('📚', 'А уроки сделаны?', Color(0xFF283593)),
  Prank('🤖', 'Я слежу за тобой', Color(0xFF212121), fg: Color(0xFF76FF03)),
  Prank('🎁', 'Сюрприз!', Color(0xFFD81B60)),
  Prank('🦖', 'РРРР!', Color(0xFF2E7D32)),
];

TextPainter _painter(String text, double size, Color color, {FontWeight weight = FontWeight.bold}) {
  return TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(fontSize: size, color: color, fontWeight: weight, height: 1.15),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: _w - 200);
}

Future<Uint8List> _toPng(ui.Picture picture) async {
  final img = await picture.toImage(_w.toInt(), _h.toInt());
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return data!.buffer.asUint8List();
}

/// Картинка с эмодзи и текстом, 1920×1080.
Future<Uint8List> renderCard(Prank p) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, _w, _h));
  canvas.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = p.bg);

  final parts = <TextPainter>[
    if (p.emoji.isNotEmpty) _painter(p.emoji, 260, p.fg),
    if (p.text.isNotEmpty) _painter(p.text, p.text.length > 22 ? 96.0 : 130.0, p.fg),
    if (p.small.isNotEmpty) _painter(p.small, 52, p.fg.withAlpha(210), weight: FontWeight.normal),
  ];
  const gap = 30.0;
  final barH = p.progress == null ? 0.0 : 60.0;
  final total = parts.fold<double>(0, (s, t) => s + t.height) + gap * math.max(0, parts.length - 1) + barH;
  var y = (_h - total) / 2;
  for (final t in parts) {
    t.paint(canvas, Offset((_w - t.width) / 2, y));
    y += t.height + gap;
  }
  final progress = p.progress;
  if (progress != null) {
    const barW = 1000.0;
    final left = (_w - barW) / 2;
    final rect = RRect.fromRectAndRadius(Rect.fromLTWH(left, y + 10, barW, 24), const Radius.circular(12));
    canvas.drawRRect(rect, Paint()..color = p.fg.withAlpha(60));
    final fill = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, y + 10, math.max(24, barW * progress), 24), const Radius.circular(12));
    canvas.drawRRect(fill, Paint()..color = p.fg);
    final pct = _painter('${(progress * 100).round()}%', 44, p.fg, weight: FontWeight.normal);
    pct.paint(canvas, Offset((_w - pct.width) / 2, y + 50));
  }
  return _toPng(recorder.endRecording());
}

/// Фото из галереи → 1920×1080 с чёрными полями.
Future<Uint8List> renderPhoto(Uint8List bytes) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final desc = await ui.ImageDescriptor.encoded(buffer);
  final scale = math.min(1.0, math.min(_w / desc.width, _h / desc.height));
  final codec = await desc.instantiateCodec(
    targetWidth: math.max(1, (desc.width * scale).round()),
    targetHeight: math.max(1, (desc.height * scale).round()),
  );
  final frame = await codec.getNextFrame();
  final image = frame.image;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, _w, _h));
  canvas.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = Colors.black);
  final iw = image.width.toDouble();
  final ih = image.height.toDouble();
  final fit = math.min(_w / iw, _h / ih);
  final dw = iw * fit;
  final dh = ih * fit;
  canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, iw, ih),
    Rect.fromLTWH((_w - dw) / 2, (_h - dh) / 2, dw, dh),
    Paint()..filterQuality = FilterQuality.high,
  );
  final png = await _toPng(recorder.endRecording());
  image.dispose();
  codec.dispose();
  desc.dispose();
  buffer.dispose();
  return png;
}

// ---------- Особые картинки-приколы ----------

Future<Uint8List> _draw(void Function(Canvas c) paint) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, _w, _h));
  paint(canvas);
  return _toPng(recorder.endRecording());
}

void _center(Canvas c, TextPainter t, double y) => t.paint(c, Offset((_w - t.width) / 2, y));

/// «Нет сигнала», как у настоящего телевизора.
Future<Uint8List> renderNoSignal() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = Colors.black);
      final box = RRect.fromRectAndRadius(
          const Rect.fromLTWH(_w / 2 - 330, _h / 2 - 110, 660, 220), const Radius.circular(18));
      c.drawRRect(box, Paint()..color = const Color(0xFF2B2B2B));
      _center(c, _painter('Нет сигнала', 72, Colors.white), _h / 2 - 80);
      _center(c, _painter('HDMI 1', 40, const Color(0xFFAAAAAA), weight: FontWeight.normal), _h / 2 + 15);
    });

/// «Разбитый экран» — трещины от точки удара.
Future<Uint8List> renderCracked() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = const Color(0xFF0A0A0A));
      final rnd = math.Random(42);
      const cx = _w * 0.62;
      const cy = _h * 0.4;
      final line = Paint()
        ..color = const Color(0xDDFFFFFF)
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke;
      final thin = Paint()
        ..color = const Color(0x88FFFFFF)
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < 22; i++) {
        var angle = i / 22 * 2 * math.pi + rnd.nextDouble() * 0.2;
        var x = cx;
        var y = cy;
        final path = Path()..moveTo(x, y);
        for (var s = 0; s < 14; s++) {
          final len = 40 + rnd.nextDouble() * 110;
          angle += (rnd.nextDouble() - 0.5) * 0.6;
          x += math.cos(angle) * len;
          y += math.sin(angle) * len;
          path.lineTo(x, y);
          if (rnd.nextDouble() < 0.3) {
            final b = Path()..moveTo(x, y);
            final a2 = angle + (rnd.nextBool() ? 1.0 : -1.0) * (0.6 + rnd.nextDouble());
            b.lineTo(x + math.cos(a2) * 90, y + math.sin(a2) * 90);
            c.drawPath(b, thin);
          }
        }
        c.drawPath(path, line);
      }
      for (var r = 1; r <= 4; r++) {
        final ring = Path();
        for (var i = 0; i <= 24; i++) {
          final a = i / 24 * 2 * math.pi;
          final rad = r * 55 + rnd.nextDouble() * 25;
          final p = Offset(cx + math.cos(a) * rad, cy + math.sin(a) * rad);
          if (i == 0) {
            ring.moveTo(p.dx, p.dy);
          } else {
            ring.lineTo(p.dx, p.dy);
          }
        }
        c.drawPath(ring, thin);
      }
      c.drawCircle(const Offset(cx, cy), 22, Paint()..color = const Color(0x55FFFFFF));
    });

/// Шуточная «ошибка системы».
Future<Uint8List> renderFakeError() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = const Color(0xFF1565C0));
      _painter(':(', 260, Colors.white, weight: FontWeight.normal).paint(c, const Offset(180, 140));
      _painter('Телевизору нужно отдохнуть.\nСобираем информацию об ошибке…', 64, Colors.white,
              weight: FontWeight.normal)
          .paint(c, const Offset(180, 520));
      _painter('Готово: 37%   •   Код ошибки: ПУЛЬТ_У_ДРУГА', 40, const Color(0xCCFFFFFF), weight: FontWeight.normal)
          .paint(c, const Offset(180, 760));
    });

/// Фальшивая «батарейка разряжена».
Future<Uint8List> renderLowBattery() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = Colors.black);
      final body = RRect.fromRectAndRadius(
          const Rect.fromLTWH(_w / 2 - 300, _h / 2 - 260, 600, 280), const Radius.circular(30));
      c.drawRRect(
          body,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 16);
      c.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(_w / 2 + 300, _h / 2 - 170, 40, 100), const Radius.circular(8)),
          Paint()..color = Colors.white);
      c.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(_w / 2 - 275, _h / 2 - 235, 40, 230), const Radius.circular(10)),
          Paint()..color = Colors.red);
      _center(c, _painter('1%', 90, Colors.red), _h / 2 + 50);
      _center(c, _painter('Телевизор разряжен. Подключите зарядку 🔌', 52, Colors.white, weight: FontWeight.normal),
          _h / 2 + 170);
    });

/// «Битый пиксель» — маленькая яркая точка.
Future<Uint8List> renderDeadPixel() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = Colors.black);
      c.drawRect(const Rect.fromLTWH(1210, 377, 6, 6), Paint()..color = const Color(0xFF00FF44));
    });

/// Паук в углу экрана.
Future<Uint8List> renderSpider() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = const Color(0xFF111111));
      c.drawLine(const Offset(1500, 0), const Offset(1500, 330), Paint()
        ..color = const Color(0x99FFFFFF)
        ..strokeWidth = 2);
      _painter('🕷️', 260, Colors.white).paint(c, const Offset(1370, 300));
    });

/// Обратный отсчёт: одна цифра.
Future<Uint8List> renderNumber(String text, Color bg) => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = bg);
      final t = _painter(text, text.length > 3 ? 200.0 : 520.0, Colors.white);
      t.paint(c, Offset((_w - t.width) / 2, (_h - t.height) / 2));
    });

class PicFx {
  final String emoji;
  final String title;
  final Color bg;
  final Future<Uint8List> Function() make;
  const PicFx(this.emoji, this.title, this.bg, this.make);
}

final List<PicFx> specialPics = [
  PicFx('📡', 'Нет сигнала', const Color(0xFF2B2B2B), renderNoSignal),
  PicFx('💥', 'Разбитый экран', const Color(0xFF263238), renderCracked),
  PicFx('😵', 'Ошибка системы', const Color(0xFF1565C0), renderFakeError),
  PicFx('🪫', 'Батарейка села', const Color(0xFF212121), renderLowBattery),
  PicFx('🟩', 'Битый пиксель', const Color(0xFF000000), renderDeadPixel),
  PicFx('🕷️', 'Паук', const Color(0xFF111111), renderSpider),
];
