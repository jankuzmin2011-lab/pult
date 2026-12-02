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
  Prank('🍕', 'Пицца приехала!', Color(0xFFD84315)),
  Prank('🐸', 'Ква!', Color(0xFF2E7D32)),
  Prank('🐔', 'Ко-ко-ко!', Color(0xFFF9A825), fg: Colors.black),
  Prank('🐄', 'Муууу', Color(0xFF6D4C41)),
  Prank('🦆', 'Кря', Color(0xFF00838F)),
  Prank('🐷', 'Хрю-хрю', Color(0xFFEC407A)),
  Prank('🐶', 'Гав!', Color(0xFF8D6E63)),
  Prank('👽', 'Мы прилетели', Color(0xFF1B5E20), fg: Color(0xFFB2FF59)),
  Prank('🚀', 'Взлёт через 3…2…1', Color(0xFF0D47A1)),
  Prank('🧟', 'Зомби уже близко', Color(0xFF33691E)),
  Prank('🦈', 'Осторожно, акула!', Color(0xFF01579B)),
  Prank('🍩', 'Кто съел пончик?', Color(0xFFAD1457)),
  Prank('🧦', 'Убери носки!', Color(0xFF4E342E)),
  Prank('🪥', 'Зубы почистил?', Color(0xFF0277BD)),
  Prank('🛁', 'Марш мыться!', Color(0xFF006064)),
  Prank('🛏️', 'Отбой через 5 минут', Color(0xFF1A237E)),
  Prank('📝', 'Контрольная через 5 минут', Color(0xFFB71C1C)),
  Prank('🧠', 'Включи мозг', Color(0xFF6A1B9A)),
  Prank('🤓', 'Самый умный здесь — я', Color(0xFF283593)),
  Prank('🙃', 'Не смотри сюда', Color(0xFF424242)),
  Prank('👀', 'Я всё вижу', Color(0xFF000000)),
  Prank('🫵', 'Это ты сделал!', Color(0xFFC62828)),
  Prank('😂', 'Ха-ха-ха!', Color(0xFFF57F17), fg: Colors.black),
  Prank('🤡', 'Попался!', Color(0xFFE53935)),
  Prank('🥳', 'Вечеринка!', Color(0xFF8E24AA)),
  Prank('🍿', 'Кино начинается', Color(0xFF263238)),
  Prank('⚽', 'ГОООЛ!', Color(0xFF2E7D32)),
  Prank('🏀', 'Трёхочковый!', Color(0xFFE65100)),
  Prank('🏁', 'Финиш!', Color(0xFF212121)),
  Prank('💤', 'Тсс… телевизор спит', Color(0xFF1A237E)),
  Prank('📢', 'Внимание! Важное объявление', Color(0xFFD32F2F)),
  Prank('🎤', 'Караоке начинается!', Color(0xFF4A148C)),
  Prank('🧊', 'Холодно тут', Color(0xFF4FC3F7), fg: Colors.black),
  Prank('🌋', 'Жарко!', Color(0xFFBF360C)),
  Prank('🌧️', 'Дождь пошёл', Color(0xFF37474F)),
  Prank('☀️', 'Доброе утро!', Color(0xFFFFB300), fg: Colors.black),
  Prank('🌙', 'Спокойной ночи', Color(0xFF0D1B2A)),
  Prank('🎅', 'Дед Мороз уже едет', Color(0xFFC62828)),
  Prank('🎃', 'Бууу!', Color(0xFFE65100)),
  Prank('🦄', 'Единороги существуют', Color(0xFFBA68C8)),
  Prank('🐉', 'Здесь живёт дракон', Color(0xFF1B5E20)),
  Prank('🧙', 'Абракадабра!', Color(0xFF4527A0)),
  Prank('🔮', 'Я знаю твоё будущее', Color(0xFF311B92)),
  Prank('🎯', 'В яблочко!', Color(0xFFC62828)),
  Prank('🏆', 'Победитель — ты!', Color(0xFFF9A825), fg: Colors.black),
  Prank('🥇', 'Первое место', Color(0xFFFFD600), fg: Colors.black),
  Prank('📸', 'Улыбнись, тебя снимают!', Color(0xFF37474F)),
  Prank('🤐', 'Секрет', Color(0xFF212121)),
  Prank('🗝️', 'Найди ключ', Color(0xFF5D4037)),
  Prank('🧩', 'Загадка: что у меня в кармане?', Color(0xFF00695C)),
  Prank('🪄', 'Сейчас будет фокус', Color(0xFF6A1B9A)),
  Prank('🐌', 'Интернет очень медленный', Color(0xFF558B2F)),
  Prank('📶', 'Wi-Fi пропал', Color(0xFF424242)),
  Prank('🔌', 'Кто выдернул шнур?', Color(0xFF263238)),
  Prank('🧯', 'Без паники!', Color(0xFFD50000)),
  Prank('🙏', 'Пожалуйста, не трогай пульт', Color(0xFF3949AB)),
  Prank('😎', 'Крутой проектор', Color(0xFF000000)),
  Prank('📽️', 'Проектор устал. Перерыв 5 минут', Color(0xFF37474F)),
  Prank('🎬', 'Мотор! Снимаем!', Color(0xFF212121)),
  Prank('🎉', 'Урааа! Уроки отменили!', Color(0xFF7B1FA2)),
  Prank('🍰', 'Торт на столе', Color(0xFFF06292)),
  Prank('🥤', 'Кто выпил мой сок?', Color(0xFFEF6C00)),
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

// ---------- Ещё обманки (больше для проекторов) ----------

Future<Uint8List> _warning(String icon, String title, String text, Color bg) => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = bg);
      _center(c, _painter(icon, 200, Colors.white), 140);
      _center(c, _painter(title, 76, Colors.white), 470);
      _center(c, _painter(text, 44, const Color(0xDDFFFFFF), weight: FontWeight.normal), 620);
    });

Future<Uint8List> renderColorBars() => _draw((c) {
      const colors = [
        Color(0xFFC0C0C0), Color(0xFFC0C000), Color(0xFF00C0C0), Color(0xFF00C000),
        Color(0xFFC000C0), Color(0xFFC00000), Color(0xFF0000C0),
      ];
      const bw = _w / 7;
      for (var i = 0; i < 7; i++) {
        c.drawRect(Rect.fromLTWH(i * bw, 0, bw + 1, _h * 0.75), Paint()..color = colors[i]);
      }
      c.drawRect(const Rect.fromLTWH(0, _h * 0.75, _w, _h * 0.25), Paint()..color = const Color(0xFF101010));
      final box = RRect.fromRectAndRadius(const Rect.fromLTWH(_w / 2 - 380, _h * 0.32, 760, 150), const Radius.circular(10));
      c.drawRRect(box, Paint()..color = Colors.black);
      _center(c, _painter('ПРОФИЛАКТИКА', 96, Colors.white), _h * 0.32 + 18);
    });

Future<Uint8List> renderTestGrid() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = Colors.black);
      final line = Paint()
        ..color = Colors.white
        ..strokeWidth = 2;
      for (var x = 0.0; x <= _w; x += 120) {
        c.drawLine(Offset(x, 0), Offset(x, _h), line);
      }
      for (var y = 0.0; y <= _h; y += 120) {
        c.drawLine(Offset(0, y), Offset(_w, y), line);
      }
      c.drawCircle(const Offset(_w / 2, _h / 2), 420, line..style = PaintingStyle.stroke);
      _center(c, _painter('Настройка изображения…', 54, Colors.yellow), _h / 2 - 30);
    });

Future<Uint8List> renderSearching() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = const Color(0xFF0D47A1));
      _center(c, _painter('Поиск источника…', 70, Colors.white), _h / 2 - 60);
      _center(c, _painter('Проверьте подключение кабеля', 40, const Color(0xCCFFFFFF), weight: FontWeight.normal),
          _h / 2 + 40);
    });

Future<Uint8List> renderLocked() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = const Color(0xFF111111));
      _center(c, _painter('🔒', 200, Colors.white), 160);
      _center(c, _painter('Проектор заблокирован', 76, Colors.white), 480);
      final box = RRect.fromRectAndRadius(const Rect.fromLTWH(_w / 2 - 300, 620, 600, 110), const Radius.circular(14));
      c.drawRRect(box, Paint()..color = const Color(0xFF333333));
      _center(c, _painter('Введите пароль: _ _ _ _', 52, Colors.white, weight: FontWeight.normal), 645);
    });

Future<Uint8List> renderFinger() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = const Color(0xFF1C1C1C));
      final rect = const Rect.fromLTWH(_w * 0.55, _h * 0.35, _w * 0.7, _h * 1.1);
      c.drawOval(
          rect,
          Paint()
            ..shader = const RadialGradient(colors: [Color(0xFFE0A88A), Color(0xFFB57258), Color(0x001C1C1C)])
                .createShader(rect));
    });

Future<Uint8List> renderDust() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = const Color(0xFFF5F5F5));
      final rnd = math.Random(3);
      final p = Paint()..color = const Color(0x99555555);
      for (var i = 0; i < 160; i++) {
        c.drawCircle(Offset(rnd.nextDouble() * _w, rnd.nextDouble() * _h), 1 + rnd.nextDouble() * 6, p);
      }
      for (var i = 0; i < 6; i++) {
        final x = rnd.nextDouble() * _w;
        c.drawLine(Offset(x, 0), Offset(x + 30, _h), Paint()
          ..color = const Color(0x55444444)
          ..strokeWidth = 1.5);
      }
    });

Future<Uint8List> renderBlackSpot() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = Colors.white);
      const rect = Rect.fromLTWH(_w * 0.4, _h * 0.3, 380, 300);
      c.drawOval(
          rect,
          Paint()
            ..shader = const RadialGradient(colors: [Color(0xFF000000), Color(0xFF333333), Color(0x00FFFFFF)])
                .createShader(rect));
    });

Future<Uint8List> renderCockroach() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = const Color(0xFFEEEEEE));
      c.save();
      c.translate(1300, 700);
      c.rotate(-0.6);
      _painter('🪳', 150, Colors.white).paint(c, Offset.zero);
      c.restore();
    });

Future<Uint8List> renderCatPaw() => _draw((c) {
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = const Color(0xFF0E0E0E));
      _painter('🐾', 500, Colors.white).paint(c, const Offset(1050, 420));
      _painter('Кот закрыл объектив', 48, const Color(0x99FFFFFF), weight: FontWeight.normal)
          .paint(c, const Offset(120, 120));
    });

final List<PicFx> morePics = [
  PicFx('💡', 'Лампа перегорела', const Color(0xFFE65100),
      () => _warning('⚠️', 'Лампа проектора перегорела', 'Код ошибки: E-PULT-42. Обратитесь к технику', const Color(0xFFBF360C))),
  PicFx('🌀', 'Фильтр засорился', const Color(0xFF5D4037),
      () => _warning('🌀', 'Воздушный фильтр засорился', 'Подуйте в проектор 3 раза 😄', const Color(0xFF4E342E))),
  PicFx('🌡️', 'Перегрев', const Color(0xFFC62828),
      () => _warning('🌡️', 'Проектор перегрелся!', 'Выключение через 60 секунд…', const Color(0xFFB71C1C))),
  PicFx('🦠', 'Вирус!', const Color(0xFF1B5E20),
      () => _warning('🦠', 'Найден вирус «Смехотун-2026»', 'Удаление… 3%. Не выключайте устройство', const Color(0xFF1B5E20))),
  PicFx('⬆️', 'Обновление прошивки', const Color(0xFF0D47A1),
      () => _warning('⏳', 'Обновление прошивки 1%', 'Не выключайте проектор. Осталось 9 часов', const Color(0xFF0D47A1))),
  PicFx('🔋', 'Энергосбережение', const Color(0xFF212121),
      () => _warning('🌙', 'Режим энергосбережения', 'Нажмите любую кнопку, чтобы продолжить', const Color(0xFF111111))),
  PicFx('📶', 'Слабый сигнал', const Color(0xFF37474F),
      () => _warning('📶', 'Слабый сигнал', 'Поверните антенну на 90°', const Color(0xFF263238))),
  PicFx('🌈', 'Профилактика', const Color(0xFF00C0C0), renderColorBars),
  PicFx('🎯', 'Сетка настройки', const Color(0xFF000000), renderTestGrid),
  PicFx('🔍', 'Поиск источника', const Color(0xFF0D47A1), renderSearching),
  PicFx('🔒', 'Проектор заблокирован', const Color(0xFF111111), renderLocked),
  PicFx('👆', 'Палец на объективе', const Color(0xFFB57258), renderFinger),
  PicFx('🌫️', 'Пыль и царапины', const Color(0xFF9E9E9E), renderDust),
  PicFx('⚫', 'Чёрное пятно', const Color(0xFF424242), renderBlackSpot),
  PicFx('🪳', 'Таракан на экране', const Color(0xFFBDBDBD), renderCockroach),
  PicFx('🐾', 'Кот на объективе', const Color(0xFF0E0E0E), renderCatPaw),
  PicFx('🍕', 'Проектор голоден', const Color(0xFFE65100),
      () => _warning('🍕', 'Проектор проголодался', 'Покормите его пиццей, иначе он выключится', const Color(0xFFBF360C))),
  PicFx('🧻', 'Закончились пиксели', const Color(0xFF37474F),
      () => _warning('🧻', 'Закончились пиксели', 'Вставьте новую пачку пикселей и нажмите OK', const Color(0xFF263238))),
  PicFx('🤖', 'Захват роботами', const Color(0xFF212121),
      () => _warning('🤖', 'Проектор захвачен роботами', 'Люди, сохраняйте спокойствие. Бип-буп.', const Color(0xFF111111))),
  PicFx('🐒', 'Обезьянка нажала', const Color(0xFF6D4C41),
      () => _warning('🐒', 'Обезьянка нажала не ту кнопку', 'Восстанавливаем бананы… 12%', const Color(0xFF4E342E))),
  PicFx('💩', 'Кто-то пукнул', const Color(0xFF5D4037),
      () => _warning('💨', 'Внимание: рядом пукнули', 'Проектор задыхается. Откройте окно!', const Color(0xFF3E2723))),
  PicFx('🥱', 'Скучно', const Color(0xFF4527A0),
      () => _warning('🥱', 'Проектору скучно', 'Включаю мультики через 3… 2… 1…', const Color(0xFF311B92))),
  PicFx('📵', 'Телефон на уроке', const Color(0xFFB71C1C),
      () => _warning('📵', 'Обнаружен телефон!', 'Положите телефон на стол учителя 😄', const Color(0xFFB71C1C))),
  PicFx('🧛', 'Проектор-вампир', const Color(0xFF1A0000),
      () => _warning('🧛', 'Проектор боится света', 'Выключите лампы, а то он укусит', const Color(0xFF1A0000))),
  PicFx('🕹️', 'Режим игры', const Color(0xFF1B5E20),
      () => _warning('🕹️', 'Включён режим игры', 'Урок продолжится после 3 побед', const Color(0xFF1B5E20))),
  PicFx('🧠', 'Мозг перегружен', const Color(0xFF880E4F),
      () => _warning('🧠', 'Мозг проектора перегружен', 'Слишком много умных мыслей. Перерыв!', const Color(0xFF880E4F))),
  PicFx('🦖', 'Динозавр в проекторе', const Color(0xFF33691E),
      () => _warning('🦖', 'В проекторе живёт динозавр', 'Не стучите по нему, он спит', const Color(0xFF33691E))),
  PicFx('🧲', 'Магнитная буря', const Color(0xFF4A148C),
      () => _warning('🧲', 'Магнитная буря!', 'Картинка может улететь в окно', const Color(0xFF4A148C))),
];
