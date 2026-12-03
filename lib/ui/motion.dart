// Анимации, которые делают приложение «живым»:
// заставка, талисман, появление плиток, волна ИК-сигнала, конфетти, мигающий курсор.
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

// ---------------- Талисман ----------------

/// Талисман в шапке: тихонько покачивается, при нажатии подпрыгивает и пускает облачко.
class MascotButton extends StatefulWidget {
  const MascotButton({super.key, required this.onTap, this.size = 44});
  final VoidCallback onTap;
  final double size;

  @override
  State<MascotButton> createState() => _MascotButtonState();
}

class _MascotButtonState extends State<MascotButton> with TickerProviderStateMixin {
  late final AnimationController _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late final AnimationController _jump = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void initState() {
    super.initState();
    if (!_calm) _idle.repeat();
  }

  @override
  void dispose() {
    _idle.dispose();
    _jump.dispose();
    super.dispose();
  }

  void _tap() {
    widget.onTap();
    _jump.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _tap,
      child: AnimatedBuilder(
        animation: Listenable.merge([_idle, _jump]),
        builder: (context, _) {
          final t = _idle.value * 2 * math.pi;
          final j = _jump.value;
          final hop = math.sin(j * math.pi) * -14; // прыжок
          final spin = math.sin(j * math.pi * 2) * 0.35;
          final squash = j > 0 && j < 0.15 ? 1 - j * 0.8 : 1.0;
          return SizedBox(
            width: widget.size + 24,
            height: widget.size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // облачко
                if (j > 0 && j < 1)
                  Positioned(
                    left: -6 - j * 22,
                    bottom: -4 + j * 6,
                    child: Opacity(
                      opacity: (1 - j).clamp(0.0, 1.0).toDouble(),
                      child: Transform.scale(scale: 0.6 + j * 0.9, child: const Text('💨', style: TextStyle(fontSize: 18))),
                    ),
                  ),
                Positioned(
                  left: 0,
                  top: 0,
                  child: Transform.translate(
                    offset: Offset(0, hop + math.sin(t) * 1.6),
                    child: Transform.rotate(
                      angle: spin + math.sin(t) * 0.05,
                      child: Transform.scale(
                        scaleY: squash,
                        scaleX: 2 - squash,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(widget.size * 0.3),
                          child: Image.asset('assets/mascot.png', width: widget.size, height: widget.size),
                        ),
                      ),
                    ),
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

// ---------------- Конфетти ----------------

class Confetti {
  /// Праздничный взрыв конфетти поверх экрана (например, когда всё получилось).
  static void burst(BuildContext context) {
    if (_calm) return;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    late OverlayEntry e;
    e = OverlayEntry(builder: (_) => _ConfettiLayer(onDone: () => e.remove()));
    overlay.insert(e);
  }
}

class _ConfettiLayer extends StatefulWidget {
  const _ConfettiLayer({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_ConfettiLayer> createState() => _ConfettiLayerState();
}

class _ConfettiLayerState extends State<_ConfettiLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..forward().whenComplete(widget.onDone);
  final List<_Bit> _bits = [];

  @override
  void initState() {
    super.initState();
    final r = math.Random();
    final colors = [Pal.accentLight, Pal.brand, ...Pal.tiles.take(6)];
    for (var i = 0; i < 70; i++) {
      final a = -math.pi / 2 + (r.nextDouble() - 0.5) * 2.2;
      final v = 500 + r.nextDouble() * 700;
      _bits.add(_Bit(math.cos(a) * v, math.sin(a) * v, colors[r.nextInt(colors.length)], r.nextDouble() * 6, 5 + r.nextDouble() * 6));
    }
  }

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
        builder: (context, _) => CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_bits, _c.value)),
      ),
    );
  }
}

class _Bit {
  _Bit(this.vx, this.vy, this.color, this.spin, this.size);
  final double vx;
  final double vy;
  final Color color;
  final double spin;
  final double size;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.bits, this.t);
  final List<_Bit> bits;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = t * 1.8; // секунды
    final origin = Offset(size.width / 2, size.height * 0.72);
    for (final b in bits) {
      final x = origin.dx + b.vx * s * 0.6;
      final y = origin.dy + b.vy * s * 0.6 + 900 * s * s * 0.5;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(b.spin * s * 3);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: b.size, height: b.size * 0.55),
        Paint()..color = b.color.withAlpha(((1 - t) * 255).round().clamp(0, 255).toInt()),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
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

class _IntroSplashState extends State<IntroSplash> with SingleTickerProviderStateMixin {
  /// Показываем один раз за запуск (не при смене темы).
  static bool _shown = false;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  bool _done = false;

  @override
  void initState() {
    super.initState();
    if (_calm || _shown) {
      _done = true;
    } else {
      _shown = true;
    }
    if (_done) {
      _done = true;
    } else {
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
              final pop = Curves.elasticOut.transform((t / 0.55).clamp(0.0, 1.0).toDouble());
              final fade = t < 0.72 ? 1.0 : (1 - (t - 0.72) / 0.28).clamp(0.0, 1.0).toDouble();
              return IgnorePointer(
                child: Opacity(
                  opacity: fade,
                  child: Container(
                    color: Pal.bg,
                    alignment: Alignment.center,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(size: const Size(320, 320), painter: _RingPainter(t, Pal.accentLight)),
                        Transform.scale(
                          scale: 0.2 + 0.8 * pop,
                          child: Transform.rotate(
                            angle: (1 - pop) * -0.6,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(36),
                              child: Image.asset('assets/mascot.png', width: 132, height: 132),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: MediaQuery.of(context).size.height * 0.2,
                          child: Opacity(
                            opacity: ((t - 0.25) / 0.3).clamp(0.0, 1.0).toDouble(),
                            child: Text(Pal.mono ? '> пульт_' : 'Пульт', style: T.title.copyWith(fontSize: 28)),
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

class _RingPainter extends CustomPainter {
  _RingPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    for (var i = 0; i < 3; i++) {
      final p = ((t - 0.15 - i * 0.12) / 0.6).clamp(0.0, 1.0).toDouble();
      if (p <= 0) continue;
      canvas.drawCircle(
        c,
        70 + p * 90,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = color.withAlpha(((1 - p) * 180).round()),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.t != t;
}
