// Анимации, которые делают приложение «живым»:
// заставка, парящие устройства, появление плиток, волна ИК-сигнала, конфетти, мигающий курсор.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../ir/ir.dart';
import '../models.dart';
import 'kit.dart';

bool get _calm {
  if (Pal.motion == 2) return true;
  try {
    return Storage.instance.saver;
  } catch (_) {
    return false;
  }
}

/// Множитель длительности: «быстрые» анимации почти вдвое короче.
double get motionK => Pal.motion == 1 ? 0.55 : 1.0;

Duration _ms(int ms) => Duration(milliseconds: (ms * motionK).round());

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
  late final AnimationController _c = AnimationController(vsync: this, duration: _ms(500));
  Timer? _t;

  @override
  void initState() {
    super.initState();
    if (_calm) {
      _c.value = 1;
    } else {
      _t = Timer(_ms(32 * math.min(widget.index, 14)), () {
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
    final curve = CurvedAnimation(parent: _c, curve: Curves.easeOutQuart);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Opacity(
        opacity: Curves.easeOut.transform(_c.value.clamp(0.0, 1.0).toDouble()),
        child: Transform.translate(
          offset: Offset(0, 26 * (1 - curve.value)),
          child: Transform.scale(scale: 0.96 + 0.04 * curve.value, child: child),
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
    // Отдельные слои: двигается только картинка, карточка вокруг не перерисовывается.
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        child: RepaintBoundary(child: widget.child),
        builder: (context, child) {
          final a = _c.value * 2 * math.pi;
          return Transform.translate(
            offset: Offset(0, math.sin(a) * widget.amplitude),
            child: Transform.rotate(angle: math.sin(a + 1.2) * 0.006, child: child),
          );
        },
      ),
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
            child: RepaintBoundary(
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
      child: RepaintBoundary(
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
                    borderRadius: BorderRadius.circular(Pal.r(28)),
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
  late final AnimationController _c = AnimationController(vsync: this, duration: _ms(1750));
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
              // Material — чтобы у текста был правильный стиль (иначе Flutter рисует
              // «аварийный» жёлтый двойной подчёрк).
              return Material(
                type: MaterialType.transparency,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _c.animateTo(1, duration: const Duration(milliseconds: 260)),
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
                                  letterSpacing: 0.5 + 6 * (1 - text),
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
                              child: Image.asset('assets/renders/ust.png', width: w, cacheWidth: (w * 3).round()),
                            ),
                          ),
                        ),
                      ],
                    ),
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
      Radius.circular(Pal.r(6)),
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


// ---------------- Наклон карточки за пальцем ----------------

/// Карточка наклоняется в 3D к пальцу, по ней бежит блик — как у дорогих банковских карт.
class TiltCard extends StatefulWidget {
  const TiltCard({super.key, required this.child, this.radius = 30, this.maxTilt = 0.07});
  final Widget child;
  final double radius;
  final double maxTilt;

  @override
  State<TiltCard> createState() => _TiltCardState();
}

class _TiltCardState extends State<TiltCard> {
  Offset _t = Offset.zero; // −1…1
  bool _down = false;
  Offset? _start;
  bool _swipe = false;

  void _set(Offset local, Size size) {
    if (_calm || size.isEmpty || _swipe) return;
    final x = (local.dx / size.width * 2 - 1).clamp(-1.0, 1.0).toDouble();
    final y = (local.dy / size.height * 2 - 1).clamp(-1.0, 1.0).toDouble();
    setState(() {
      _t = Offset(x, y);
      _down = true;
    });
  }

  void _release() {
    if (!_down) return;
    setState(() {
      _t = Offset.zero;
      _down = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        return Listener(
          onPointerDown: (e) {
            _start = e.localPosition;
            _swipe = false;
            _set(e.localPosition, size);
          },
          onPointerMove: (e) {
            final st = _start;
            // палец поехал в сторону — это листание карусели, наклон убираем
            if (!_swipe && st != null && (e.localPosition - st).distance > 12) {
              _swipe = true;
              _release();
              return;
            }
            _set(e.localPosition, size);
          },
          onPointerUp: (_) => _release(),
          onPointerCancel: (_) => _release(),
          child: TweenAnimationBuilder<Offset>(
            tween: Tween(end: _t),
            duration: _down ? const Duration(milliseconds: 180) : _ms(420),
            curve: Curves.easeOutCubic,
            child: widget.child,
            builder: (context, o, child) {
              if (o == Offset.zero) return child!;
              final m = Matrix4.identity()
                ..setEntry(3, 2, 0.0009)
                ..rotateX(o.dy * widget.maxTilt)
                ..rotateY(-o.dx * widget.maxTilt);
              final glare = math.min(1.0, o.distance);
              return Transform(
                alignment: Alignment.center,
                transform: m,
                child: Stack(
                  children: [
                    child!,
                    Positioned.fill(
                      child: IgnorePointer(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(Pal.r(widget.radius)),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment(o.dx, o.dy),
                                radius: 0.9,
                                colors: [Colors.white.withAlpha((34 * glare).round()), Colors.white.withAlpha(0)],
                              ),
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
      },
    );
  }
}

// ---------------- Пробегающий отблеск ----------------

/// Раз в несколько секунд по карточке пробегает мягкий отблеск света.
class Sheen extends StatefulWidget {
  const Sheen({super.key, required this.child, this.radius = 30, this.periodSeconds = 7, this.delay = 0});
  final Widget child;
  final double radius;
  final int periodSeconds;
  final double delay; // 0…1, чтобы карточки не блестели одновременно

  @override
  State<Sheen> createState() => _SheenState();
}

class _SheenState extends State<Sheen> with SingleTickerProviderStateMixin {
  // Анимация крутится только во время самого блика (~1 с), а не постоянно.
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1150));
  Timer? _t;

  @override
  void initState() {
    super.initState();
    if (_calm) return;
    final first = Duration(milliseconds: (1200 + widget.delay * widget.periodSeconds * 1000).round());
    _t = Timer(first, () {
      _shine();
      _t = Timer.periodic(Duration(seconds: widget.periodSeconds), (_) => _shine());
    });
  }

  void _shine() {
    if (!mounted) return;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_calm) return widget.child;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Pal.r(widget.radius)),
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) {
                    final t = _c.value;
                    if (t == 0 || t == 1) return const SizedBox();
                    final p = Curves.easeInOut.transform(t) * 1.6 - 0.3; // −0.3…1.3
                    final a = math.sin(t * math.pi);
                    final stops = [p - 0.14, p, p + 0.14].map((v) => v.clamp(0.0, 1.0).toDouble()).toList();
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: const Alignment(-1, -0.7),
                          end: const Alignment(1, 0.7),
                          colors: [
                            Colors.white.withAlpha(0),
                            Colors.white.withAlpha((30 * a).round()),
                            Colors.white.withAlpha(0),
                          ],
                          stops: stops,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------- Смена вкладок ----------------

/// Вкладка плавно «проявляется»: лёгкий подъём, проявление и масштаб.
class TabReveal extends StatefulWidget {
  const TabReveal({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<TabReveal> createState() => _TabRevealState();
}

class _TabRevealState extends State<TabReveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: _ms(340), value: 1);
  late final Animation<double> _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
  late final Animation<Offset> _slide =
      Tween(begin: const Offset(0, 0.012), end: Offset.zero).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));

  @override
  void didUpdateWidget(covariant TabReveal old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active && !_calm) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(opacity: _fade, child: SlideTransition(position: _slide, child: widget.child));
  }
}

// ---------------- Шапка при прокрутке ----------------

/// Когда большой заголовок уезжает вверх, появляется компактная размытая шапка.
class ScrollTitleBar extends StatelessWidget {
  const ScrollTitleBar({super.key, required this.controller, required this.title});
  final ScrollController controller;
  final String title;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final o = controller.hasClients && controller.positions.length == 1 ? controller.offset : 0.0;
        final t = ((o - 34) / 36).clamp(0.0, 1.0).toDouble();
        if (t == 0) return const SizedBox.shrink();
        return IgnorePointer(
          child: Opacity(
            opacity: t,
            child: ClipRect(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 24 * t, sigmaY: 24 * t),
                child: Container(
                  height: top + 46,
                  padding: EdgeInsets.only(top: top, left: 60, right: 60),
                  decoration: BoxDecoration(
                    color: Pal.bg.withAlpha(190),
                    border: Border(bottom: BorderSide(color: Pal.line, width: 0.6)),
                  ),
                  alignment: Alignment.center,
                  child: Transform.translate(
                    offset: Offset(0, 8 * (1 - t)),
                    child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.headline),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------- Секрет открыт ----------------

/// Замок открывается, вокруг расходятся кольца, и появляется надпись.
class SecretReveal {
  static void show(BuildContext context) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    late OverlayEntry e;
    e = OverlayEntry(builder: (_) => _SecretLayer(onDone: () => e.remove()));
    overlay.insert(e);
  }
}

class _SecretLayer extends StatefulWidget {
  const _SecretLayer({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_SecretLayer> createState() => _SecretLayerState();
}

class _SecretLayerState extends State<_SecretLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))
    ..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0).toDouble();

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final inT = Curves.easeOutCubic.transform(_seg(t, 0, 0.18));
            final open = Curves.easeOutBack.transform(_seg(t, 0.2, 0.42));
            final rings = _seg(t, 0.25, 0.9);
            final text = Curves.easeOut.transform(_seg(t, 0.4, 0.6));
            final out = Curves.easeIn.transform(_seg(t, 0.82, 1));
            const green = Color(0xFF39FF88);
            return Opacity(
              opacity: 1 - out,
              child: Container(
                color: Color.fromRGBO(0, 0, 0, 0.72 * inT),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 220,
                      height: 220,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CustomPaint(size: const Size(220, 220), painter: _RingsPainter(rings, green)),
                          Transform.scale(
                            scale: 0.6 + 0.4 * inT,
                            child: Container(
                              width: 104,
                              height: 104,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFF0E1511),
                                border: Border.all(color: green.withAlpha(200), width: 2),
                                boxShadow: [BoxShadow(color: green.withAlpha((120 * open).round()), blurRadius: 40)],
                              ),
                              child: Icon(open > 0.5 ? Icons.lock_open_rounded : Icons.lock_rounded, color: green, size: 46),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Opacity(
                      opacity: text,
                      child: Transform.translate(
                        offset: Offset(0, 12 * (1 - text)),
                        child: const Column(
                          children: [
                            Text('Секрет открыт',
                                style: TextStyle(
                                    fontFamily: 'InterDisplay', fontSize: 26, fontWeight: FontWeight.w700, color: Colors.white)),
                            SizedBox(height: 6),
                            Text('Новая вкладка «Секрет» внизу', style: TextStyle(fontSize: 14, color: Color(0xCCFFFFFF))),
                          ],
                        ),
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
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final c = size.center(Offset.zero);
    for (var i = 0; i < 3; i++) {
      final k = ((t - i * 0.18) / 0.64).clamp(0.0, 1.0).toDouble();
      if (k <= 0 || k >= 1) continue;
      canvas.drawCircle(
        c,
        52 + 58 * Curves.easeOutCubic.transform(k),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * (1 - k) + 0.5
          ..color = color.withAlpha(((1 - k) * 200).round()),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingsPainter old) => old.t != t;
}
