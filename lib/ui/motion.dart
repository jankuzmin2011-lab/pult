// Анимации — спокойные и короткие, как в дорогих приложениях:
// ничего не прыгает, не пружинит, не светится и не «парит».
// Движение есть только там, где оно что-то объясняет: появление, переход, отклик на нажатие.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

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

/// Множитель длительности: «быстрые» анимации заметно короче.
double get motionK => Pal.motion == 1 ? 0.6 : 1.0;

Duration _ms(int ms) => Duration(milliseconds: (ms * motionK).round());

/// Единая кривая: быстрый старт и мягкая остановка, без перелёта и пружины.
const Curve kEase = Cubic(0.2, 0.0, 0.0, 1.0);

// ---------------- Плавное появление ----------------

/// Появляется: проявляется и чуть поднимается (без масштаба и пружины).
class Appear extends StatefulWidget {
  const Appear({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: _ms(320));
  Timer? _t;

  @override
  void initState() {
    super.initState();
    if (_calm) {
      _c.value = 1;
    } else if (widget.index <= 0) {
      _c.forward();
    } else {
      _t = Timer(_ms(16 * math.min(widget.index, 8)), () {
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
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final v = _c.value;
        if (v >= 1) return child!;
        return Opacity(
          opacity: Curves.easeOut.transform(v),
          child: Transform.translate(offset: Offset(0, 10 * (1 - kEase.transform(v))), child: child),
        );
      },
    );
  }
}

// ---------------- Совместимость: «живые» эффекты выключены ----------------

/// Раньше устройство «парило». В строгом дизайне картинка стоит спокойно.
class Floating extends StatelessWidget {
  const Floating({super.key, required this.child, this.amplitude = 0, this.seconds = 0});
  final Widget child;
  final double amplitude;
  final double seconds;

  @override
  Widget build(BuildContext context) => child;
}

/// Раньше вокруг устройства вспыхивал свет. Отклик теперь — вибрация и нажатие кнопки.
class SignalGlow extends StatelessWidget {
  const SignalGlow({super.key, required this.child, this.color = const Color(0x00000000)});
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => child;
}

/// Раньше сверху расходилась «волна» сигнала. Убрана: отвлекает.
class IrPulseOverlay extends StatelessWidget {
  const IrPulseOverlay({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Раньше карточка наклонялась за пальцем. Убрано: выглядело игрушечно.
class TiltCard extends StatelessWidget {
  const TiltCard({super.key, required this.child, this.radius = 0, this.maxTilt = 0});
  final Widget child;
  final double radius;
  final double maxTilt;

  @override
  Widget build(BuildContext context) => child;
}

/// Раньше по карточке пробегал блик. Убрано.
class Sheen extends StatelessWidget {
  const Sheen({super.key, required this.child, this.radius = 0, this.periodSeconds = 0, this.delay = 0});
  final Widget child;
  final double radius;
  final int periodSeconds;
  final double delay;

  @override
  Widget build(BuildContext context) => child;
}

// ---------------- Короткие сообщения поверх экрана ----------------

/// Небольшая плашка с иконкой по центру экрана (как системные уведомления в iOS).
class Hud {
  static OverlayEntry? _cur;

  /// Новая плашка заменяет предыдущую (а не ложится поверх).
  static void show(BuildContext context, {required IconData icon, required String text}) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final prev = _cur;
    _cur = null;
    prev?.remove();
    late OverlayEntry e;
    e = OverlayEntry(
      builder: (_) => _HudLayer(
        icon: icon,
        text: text,
        onDone: () {
          if (identical(_cur, e)) {
            _cur = null;
            e.remove();
          }
        },
      ),
    );
    _cur = e;
    overlay.insert(e);
  }
}

class _HudLayer extends StatefulWidget {
  const _HudLayer({required this.icon, required this.text, required this.onDone});
  final IconData icon;
  final String text;
  final VoidCallback onDone;

  @override
  State<_HudLayer> createState() => _HudLayerState();
}

class _HudLayerState extends State<_HudLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700))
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
            final inT = kEase.transform(_seg(t, 0, 0.12));
            final out = Curves.easeIn.transform(_seg(t, 0.82, 1));
            return Align(
              alignment: const Alignment(0, 0.1),
              child: Opacity(
                opacity: inT * (1 - out),
                child: Transform.scale(
                  scale: 0.97 + 0.03 * inT,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 300),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    decoration: BoxDecoration(
                      color: Pal.dark ? const Color(0xF21C1C1F) : const Color(0xF7FFFFFF),
                      borderRadius: BorderRadius.circular(Pal.r(18)),
                      border: Border.all(color: Pal.line, width: 0.7),
                      boxShadow: const [BoxShadow(color: Color(0x2E000000), blurRadius: 24, offset: Offset(0, 8))],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(widget.icon, color: Pal.text, size: 20),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(widget.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: T.body.copyWith(fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// «Готово» после настройки и добавления устройства.
class Confetti {
  static void burst(BuildContext context) {
    if (_calm) return;
    Hud.show(context, icon: Icons.check_rounded, text: 'Готово');
  }
}

/// Секретная вкладка открыта.
class SecretReveal {
  static void show(BuildContext context) =>
      Hud.show(context, icon: Icons.lock_open_rounded, text: 'Секретная вкладка открыта');
}

// ---------------- Мигающий курсор ----------------

/// «_» как в терминале — только для хакерских стилей.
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

/// Короткая строгая заставка: на чёрном проявляется слово «ПУЛЬТ» и растворяется.
/// Тап — пропустить.
class IntroSplash extends StatefulWidget {
  const IntroSplash({super.key, required this.child});
  final Widget child;

  @override
  State<IntroSplash> createState() => _IntroSplashState();
}

class _IntroSplashState extends State<IntroSplash> with SingleTickerProviderStateMixin {
  /// Показываем один раз за запуск (не при смене темы).
  static bool _shown = false;
  late final AnimationController _c = AnimationController(vsync: this, duration: _ms(1150));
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
              final text = Curves.easeOut.transform(_seg(t, 0.0, 0.38));
              final out = Curves.easeInOut.transform(_seg(t, 0.6, 1.0));
              return Material(
                type: MaterialType.transparency,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _c.animateTo(1, duration: const Duration(milliseconds: 200)),
                  child: Opacity(
                    opacity: 1 - out,
                    child: Container(
                      color: Colors.black,
                      alignment: Alignment.center,
                      child: Opacity(
                        opacity: text,
                        child: Text(
                          'ПУЛЬТ',
                          style: TextStyle(
                            fontFamily: Pal.mono ? 'monospace' : 'Inter',
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 7 + 3 * (1 - text),
                            // «Шампань» — благородное золото на чёрном
                            color: Pal.accentIdx == Pal.champagne ? const Color(0xFFD4BC8C) : Colors.white,
                          ),
                        ),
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

// ---------------- Смена вкладок ----------------

/// Вкладка мягко проявляется (без сдвигов).
class TabReveal extends StatefulWidget {
  const TabReveal({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<TabReveal> createState() => _TabRevealState();
}

class _TabRevealState extends State<TabReveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: _ms(220), value: 1);
  late final Animation<double> _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);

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
  Widget build(BuildContext context) => FadeTransition(opacity: _fade, child: widget.child);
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
        final t = ((o - 34) / 30).clamp(0.0, 1.0).toDouble();
        if (t == 0) return const SizedBox.shrink();
        return IgnorePointer(
          child: Opacity(
            opacity: t,
            child: ClipRect(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  height: top + 46,
                  padding: EdgeInsets.only(top: top, left: 60, right: 60),
                  decoration: BoxDecoration(
                    color: Pal.bg.withAlpha(200),
                    border: Border(bottom: BorderSide(color: Pal.line, width: 0.6)),
                  ),
                  alignment: Alignment.center,
                  child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.headline),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
