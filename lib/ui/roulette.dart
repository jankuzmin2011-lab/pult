// Рулетка приколов: колесо крутится, замедляется со щелчками и само запускает
// выпавший прикол на проекторе или телевизоре.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../fun/fun.dart';
import 'kit.dart';

Future<void> showPrankRoulette(BuildContext context,
    {required List<FunTrick> tricks, required void Function(FunTrick t) onRun}) {
  if (tricks.isEmpty) return Future<void>.value();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Pal.sheet,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Pal.r(28)))),
    builder: (context) => _Roulette(tricks: tricks, onRun: onRun),
  );
}

/// Кнопка-баннер «Рулетка приколов».
class RouletteBanner extends StatelessWidget {
  const RouletteBanner({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = Pal.accentLight;
    return Pressable(
      onTap: onTap,
      scale: 0.97,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Pal.r(22)),
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color.alphaBlend(a.withAlpha(40), Pal.surface), Pal.surface],
          ),
          border: Border.all(color: a.withAlpha(90), width: 0.9),
        ),
        child: Row(
          children: [
            const _MiniWheel(),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Рулетка приколов', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.headline),
                  const SizedBox(height: 2),
                  Text('Крутите — выпавший прикол запустится сам',
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: T.sub),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Pal.faint),
          ],
        ),
      ),
    );
  }
}

/// Маленькое колесо на баннере (медленно вращается).
class _MiniWheel extends StatefulWidget {
  const _MiniWheel();

  @override
  State<_MiniWheel> createState() => _MiniWheelState();
}

class _MiniWheelState extends State<_MiniWheel> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 9));

  @override
  void initState() {
    super.initState();
    if (Pal.motion != 2) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: 46,
        height: 46,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            painter: _WheelPainter(
              angle: _c.value * 2 * math.pi,
              icons: const [],
              count: 8,
              accent: Pal.accentLight,
              base: Pal.surface2,
              ink: Pal.text,
              win: -1,
              glow: 0,
              bulbs: false,
              bulbPhase: 0,
            ),
          ),
        ),
      ),
    );
  }
}

class _Roulette extends StatefulWidget {
  const _Roulette({required this.tricks, required this.onRun});
  final List<FunTrick> tricks;
  final void Function(FunTrick t) onRun;

  @override
  State<_Roulette> createState() => _RouletteState();
}

class _RouletteState extends State<_Roulette> with TickerProviderStateMixin {
  final math.Random _rnd = math.Random();
  late final List<FunTrick> _items = (List.of(widget.tricks)..shuffle(_rnd)).take(8).toList();
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4300))
    ..addListener(_tick)
    ..addStatusListener(_status);
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  double _from = 0;
  double _to = 0;
  int _last = -1;
  int _win = -1;
  bool _launched = false;

  int get _n => _items.length;
  double get _seg => 2 * math.pi / _n;
  double get _angle => _from + (_to - _from) * Curves.easeOutQuart.transform(_c.value);

  /// Какой сектор сейчас под стрелкой (стрелка сверху, колесо крутится по часовой).
  int _segAt(double angle) {
    final a = ((-angle) % (2 * math.pi) + 2 * math.pi) % (2 * math.pi);
    return (a / _seg).floor() % _n;
  }

  void _tick() {
    final s = _segAt(_angle);
    if (s != _last) {
      _last = s;
      Haptics.select();
    }
    setState(() {});
  }

  void _status(AnimationStatus st) {
    if (st != AnimationStatus.completed) return;
    setState(() => _win = _segAt(_angle));
    Haptics.success();
    _glow.repeat(reverse: true);
    Future<void>.delayed(const Duration(milliseconds: 1300), () {
      if (!mounted || _launched) return;
      _launched = true;
      final t = _items[_win];
      Navigator.of(context).pop();
      widget.onRun(t);
    });
  }

  void _spin() {
    if (_c.isAnimating || _win >= 0) return;
    Haptics.medium();
    final win = _rnd.nextInt(_n);
    final jitter = (_rnd.nextDouble() - 0.5) * _seg * 0.6;
    final base = _angle;
    // конечный угол, при котором под стрелкой окажется середина сектора win
    var to = -(win * _seg + _seg / 2 + jitter);
    while (to < base + 5 * 2 * math.pi) {
      to += 2 * math.pi;
    }
    _from = base;
    _to = to;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = math.min(MediaQuery.of(context).size.width - 64, 320.0);
    final cur = _items[_segAt(_angle)];
    final spinning = _c.isAnimating;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(color: Pal.faint, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(height: 16),
            Text('Рулетка приколов', style: T.title),
            const SizedBox(height: 14),
            // название сектора под стрелкой — меняется, пока колесо крутится
            SizedBox(
              height: 34,
              child: Center(
                child: AnimatedScale(
                  scale: _win >= 0 ? 1.15 : 1,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutBack,
                  child: AutoText(
                    _win >= 0 || spinning ? cur.title : 'Нажмите «Крутить»',
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: T.headline.copyWith(
                      fontSize: 20,
                      color: _win >= 0 ? Pal.accentLight : (spinning ? Pal.text : Pal.muted),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: size,
              height: size + 14,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  Positioned(
                    top: 14,
                    child: GestureDetector(
                      onTap: _spin,
                      child: AnimatedBuilder(
                        animation: _glow,
                        builder: (context, _) => CustomPaint(
                          size: Size(size, size),
                          painter: _WheelPainter(
                            angle: _angle,
                            icons: [for (final t in _items) funIcon(t.emoji)],
                            count: _n,
                            accent: Pal.accentLight,
                            base: Pal.surface2,
                            ink: Pal.text,
                            win: _win,
                            glow: _glow.value,
                            bulbs: true,
                            bulbPhase: spinning ? (_c.value * 60).floor() : (_win >= 0 ? (_glow.value > 0.5 ? 1 : 0) : 0),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // стрелка
                  CustomPaint(size: const Size(28, 30), painter: _PointerPainter(Pal.text)),
                  // кнопка в центре
                  Positioned(
                    top: 14 + size / 2 - 38,
                    child: Pressable(
                      onTap: _spin,
                      scale: 0.9,
                      child: Container(
                        width: 76,
                        height: 76,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Pal.brand,
                          shape: BoxShape.circle,
                          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 16, offset: Offset(0, 6))],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _win >= 0 ? 'Запуск' : (spinning ? '…' : 'Крутить'),
                              maxLines: 1,
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Pal.on(Pal.brand)),
                            ),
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
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({
    required this.angle,
    required this.icons,
    required this.count,
    required this.accent,
    required this.base,
    required this.ink,
    required this.win,
    required this.glow,
    required this.bulbs,
    required this.bulbPhase,
  });
  final double angle;
  final List<IconData> icons;
  final int count;
  final Color accent;
  final Color base;
  final Color ink;
  final int win;
  final double glow;
  final bool bulbs;
  final int bulbPhase;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final seg = 2 * math.pi / count;
    final rim = bulbs ? r * 0.1 : r * 0.08;
    final inner = r - rim;

    // обод
    canvas.drawCircle(c, r, Paint()..color = Color.alphaBlend(ink.withAlpha(24), base));
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    for (var i = 0; i < count; i++) {
      final start = -math.pi / 2 + i * seg;
      final isWin = i == win;
      final col = isWin
          ? Color.lerp(accent, Colors.white, 0.25 * glow)!
          : (i.isEven ? Color.alphaBlend(accent.withAlpha(70), base) : Color.alphaBlend(accent.withAlpha(22), base));
      final rect = Rect.fromCircle(center: Offset.zero, radius: inner);
      canvas.drawArc(rect, start, seg, true, Paint()..color = col);
      canvas.drawLine(
        Offset.zero,
        Offset(math.cos(start), math.sin(start)) * inner,
        Paint()
          ..color = ink.withAlpha(30)
          ..strokeWidth = 1,
      );
      if (i < icons.length) {
        final mid = start + seg / 2;
        final p = Offset(math.cos(mid), math.sin(mid)) * inner * 0.68;
        final icon = icons[i];
        final tp = TextPainter(
          text: TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(
              fontFamily: icon.fontFamily,
              package: icon.fontPackage,
              fontSize: r * 0.17,
              color: isWin ? Pal.on(col) : ink.withAlpha(220),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(mid + math.pi / 2);
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
        canvas.restore();
        tp.dispose();
      }
    }
    canvas.restore();

    // лампочки на ободе
    if (bulbs) {
      const n = 24;
      for (var i = 0; i < n; i++) {
        final a = i / n * 2 * math.pi;
        final p = c + Offset(math.cos(a), math.sin(a)) * (r - rim / 2);
        final on = (i + bulbPhase) % 2 == 0;
        canvas.drawCircle(
          p,
          rim * 0.22,
          Paint()..color = on ? accent : ink.withAlpha(50),
        );
        if (on) {
          canvas.drawCircle(
            p,
            rim * 0.45,
            Paint()
              ..color = accent.withAlpha(70)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
          );
        }
      }
    }
    // тонкая обводка
    canvas.drawCircle(
      c,
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = ink.withAlpha(40),
    );
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) =>
      old.angle != angle || old.win != win || old.glow != glow || old.bulbPhase != bulbPhase || old.accent != accent;
}

class _PointerPainter extends CustomPainter {
  _PointerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawShadow(p, Colors.black, 4, false);
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PointerPainter old) => old.color != color;
}
