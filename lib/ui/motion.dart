// Анимации, которые делают приложение «живым»:
// заставка, парящие устройства, появление плиток, волна ИК-сигнала, конфетти, мигающий курсор.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ir/ir.dart';
import '../models.dart';
import 'kit.dart';

bool get _calm {
  try {
    return Storage.instance.saver;
  } catch (_) {
    return false;
  }
}

// ---------------- Плавное появление ----------------

/// Появляется снизу с лёгким «пружинящим» движением. index — очередь (лесенкой).
class Appear extends StatefulWidget {
  const Appear({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  Timer? _t;

  @override
  void initState() {
    super.initState();
    if (_calm) {
      _c.value = 1;
    } else {
      _t = Timer(Duration(milliseconds: 40 * math.min(widget.index, 14)), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _c, curve: Curves.easeOutBack);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Opacity(
        opacity: _c.value.clamp(0.0, 1.0).toDouble(),
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - curve.value)),
          child: Transform.scale(scale: 0.94 + 0.06 * curve.value, child: child),
        ),
      ),
      child: widget.child,
    );
  }
}

// ---------------- Парящее устройство ----------------

/// Устройство медленно «парит» — как в витрине дорогого магазина.
class Floating extends StatefulWidget {
  const Floating({super.key, required this.child, this.amplitude = 5, this.seconds = 4});
  final Widget child;
  final double amplitude;
  final double seconds;

  @override
  State<Floating> createState() => _FloatingState();
}

class _FloatingState extends State<Floating> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Duration(milliseconds: (widget.seconds * 1000).round()));

  @override
  void initState() {
    super.initState();
    if (!_calm) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_calm) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final a = _c.value * 2 * math.pi;
        return Transform.translate(
          offset: Offset(0, math.sin(a) * widget.amplitude),
          child: Transform.rotate(angle: math.sin(a + 1.2) * 0.006, child: child),
        );
      },
    );
  }
}

/// Мягкая вспышка света у устройства, когда уходит ИК-сигнал.
class SignalGlow extends StatefulWidget {
  const SignalGlow({super.key, required this.child, this.color = const Color(0xFF6FB8FF)});
  final Widget child;
  final Color color;

  @override
  State<SignalGlow> createState() => _SignalGlowState();
}

class _SignalGlowState extends State<SignalGlow> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  void _on() {
    if (!_calm && mounted) _c.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    IrPulse.tick.addListener(_on);
  }

  @override
  void dispose() {
    IrPulse.tick.removeListener(_on);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final t = _c.value;
                if (t == 0 || t == 1) return const SizedBox();
                final a = (math.sin(t * math.pi) * 150).round();
                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      radius: 0.45 + t * 0.35,
                      colors: [widget.color.withAlpha(a), widget.color.withAlpha(0)],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

// ---------------- Волна ИК-сигнала ----------------

/// Каждый раз, когда телефон «стреляет» ИК-сигналом, сверху расходятся волны.
class IrPulseOverlay extends StatefulWidget {
  const IrPulseOverlay({super.key});

  @override
  State<IrPulseOverlay> createState() => _IrPulseOverlayState();
}

class _IrPulseOverlayState extends State<IrPulseOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));

  @override
  void initState() {
    super.initState();
    IrPulse.tick.addListener(_fire);
  }

  void _fire() {
    if (_calm || !mounted) return;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    IrPulse.tick.removeListener(_fire);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          if (_c.value == 0 || _c.value == 1) return const SizedBox.shrink();
          return CustomPaint(
            size: const Size(double.infinity, 140),
            painter: _WavePainter(_c.value, Pal.accentLight),
          );
        },
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, -10);
    for (var i = 0; i < 3; i++) {
      final p = (t - i * 0.14).clamp(0.0, 1.0).toDouble();
      if (p <= 0) continue;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = color.withAlpha(((1 - p) * 200).round());
      canvas.drawArc(Rect.fromCircle(center: c, radius: 30 + p * 110), 0.35, math.pi - 0.7, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) => old.t != t;
}

// ---------------- «Готово» ----------------

class Confetti {
  /// Спокойная галочка «Готово» по центру экрана (как при оплате в банке).
  static void burst(BuildContext context) {
    if (_calm) return;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    late OverlayEntry e;
    e = OverlayEntry(builder: (_) => _DoneLayer(onDone: () => e.remove()));
    overlay.insert(e);
  }
}

class _DoneLayer extends StatefulWidget {
  const _DoneLayer({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_DoneLayer> createState() => _DoneLayerState();
}

class _DoneLayerState extends State<_DoneLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))
    ..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final inT = Curves.easeOutBack.transform((t / 0.3).clamp(0.0, 1.0).toDouble());
          final draw = Curves.easeOutCubic.transform(((t - 0.12) / 0.3).clamp(0.0, 1.0).toDouble());
          final out = ((t - 0.75) / 0.25).clamp(0.0, 1.0).toDouble();
          return Center(
            child: Opacity(
              opacity: (1 - out) * (t / 0.12).clamp(0.0, 1.0).toDouble(),
              child: Transform.scale(
                scale: 0.7 + 0.3 * inT - out * 0.05,
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    color: Pal.dark ? const Color(0xE6202125) : const Color(0xF2FFFFFF),
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 30, offset: Offset(0, 10))],
                  ),
                  child: CustomPaint(painter: _CheckPainter(draw, Pal.text)),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final circle = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF30D158);
    canvas.drawArc(Rect.fromCircle(center: c, radius: 32), -math.pi / 2, 2 * math.pi * t, false, circle);
    final path = Path()
      ..moveTo(c.dx - 14, c.dy + 1)
      ..lineTo(c.dx - 4, c.dy + 11)
      ..lineTo(c.dx + 15, c.dy - 10);
    final m = path.computeMetrics().first;
    canvas.drawPath(m.extractPath(0, m.length * t), circle..strokeWidth = 4.5);
  }

  @override
  bool shouldRepaint(covariant _CheckPainter old) => old.t != t;
}

// ---------------- Мигающий курсор ----------------

/// «_» как в терминале — для хакерских стилей.
class BlinkCursor extends StatefulWidget {
  const BlinkCursor({super.key, required this.style});
  final TextStyle style;

  @override
  State<BlinkCursor> createState() => _BlinkCursorState();
}

class _BlinkCursorState extends State<BlinkCursor> {
  Timer? _t;
  bool _on = true;

  @override
  void initState() {
    super.initState();
    if (!_calm) {
      _t = Timer.periodic(const Duration(milliseconds: 530), (_) {
        if (mounted) setState(() => _on = !_on);
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Opacity(opacity: _on ? 1 : 0, child: Text('_', style: widget.style.copyWith(color: Pal.accentLight)));
}

// ---------------- Заставка ----------------

/// Короткая заставка при запуске: талисман выпрыгивает, расходятся ИК-волны, всё плавно исчезает.
class IntroSplash extends StatefulWidget {
  const IntroSplash({super.key, required this.child});
  final Widget child;

  @override
  State<IntroSplash> createState() => _IntroSplashState();
}

/// Заставка: проектор в темноте включается и «показывает» название на экране.
class _IntroSplashState extends State<IntroSplash> with SingleTickerProviderStateMixin {
  /// Показываем один раз за запуск (не при смене темы).
  static bool _shown = false;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2100));
  bool _done = false;

  @override
  void initState() {
    super.initState();
    if (_calm || _shown) {
      _done = true;
    } else {
      _shown = true;
      _c.forward().whenComplete(() {
        if (mounted) setState(() => _done = true);
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0).toDouble();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (!_done)
          AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              final appear = Curves.easeOutCubic.transform(_seg(t, 0.0, 0.3));
              final beam = Curves.easeOutQuart.transform(_seg(t, 0.28, 0.55));
              final text = Curves.easeOut.transform(_seg(t, 0.45, 0.68));
              final out = Curves.easeIn.transform(_seg(t, 0.84, 1.0));
              final size = MediaQuery.of(context).size;
              final w = math.min(size.width * 0.62, 300.0);
              return IgnorePointer(
                child: Opacity(
                  opacity: 1 - out,
                  child: Container(
                    color: const Color(0xFF050506),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // луч и «экран» на стене
                        Positioned.fill(
                          child: CustomPaint(painter: _BeamPainter(beam, w)),
                        ),
                        // название на экране
                        Positioned(
                          top: size.height * 0.5 - w * 0.92 - 26,
                          child: Opacity(
                            opacity: text,
                            child: Transform.scale(
                              scale: 0.96 + 0.04 * text,
                              child: Text(
                                'Пульт',
                                style: TextStyle(
                                  fontFamily: Pal.mono ? 'monospace' : 'InterDisplay',
                                  fontSize: 40,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -1.2 + 6 * (1 - text),
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                        // сам проектор
                        Positioned(
                          top: size.height * 0.5 + 10 - 24 * (1 - appear),
                          child: Opacity(
                            opacity: appear,
                            child: Transform.scale(
                              scale: (0.92 + 0.08 * appear) * (1 + out * 0.15),
                              child: Image.asset('assets/renders/ust.png', width: w),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Луч от проектора вверх и светящийся экран.
class _BeamPainter extends CustomPainter {
  _BeamPainter(this.t, this.w);
  final double t;
  final double w;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final cx = size.width / 2;
    final top = size.height * 0.5 - w * 1.2; // верх «экрана»
    final screenH = w * 0.56;
    final from = size.height * 0.5 + w * 0.12; // окно проектора
    final halfTop = w * 0.62 * t;
    final halfBot = w * 0.18;
    final beam = Path()
      ..moveTo(cx - halfBot, from)
      ..lineTo(cx + halfBot, from)
      ..lineTo(cx + halfTop, top + screenH)
      ..lineTo(cx - halfTop, top + screenH)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color.fromRGBO(170, 205, 255, 0.28 * t), Color.fromRGBO(170, 205, 255, 0.05 * t)],
        ).createShader(Rect.fromLTRB(0, top, size.width, from)),
    );
    final screen = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, top + screenH / 2), width: w * 1.24 * t, height: screenH * (0.3 + 0.7 * t)),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      screen.inflate(18),
      Paint()
        ..color = Color.fromRGBO(120, 170, 255, 0.18 * t)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28),
    );
    canvas.drawRRect(
      screen,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.fromRGBO(40, 60, 140, t),
            Color.fromRGBO(95, 40, 150, t),
            Color.fromRGBO(220, 90, 60, t),
          ],
        ).createShader(screen.outerRect),
    );
  }

  @override
  bool shouldRepaint(covariant _BeamPainter old) => old.t != t || old.w != w;
}
