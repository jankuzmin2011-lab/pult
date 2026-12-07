// Тачпад как у пульта Apple TV: свайп — стрелки, тап — OK, удержание — «Назад».
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../drivers/driver.dart';
import 'kit.dart';
import 'pads.dart' show KeyPress;

class TouchPad extends StatefulWidget {
  const TouchPad({super.key, required this.driver, required this.press, this.onSwipe});
  final RemoteDriver driver;
  final KeyPress press;

  /// Один вызов на целый свайп (главное направление) — для секретного кода.
  final void Function(RKey k)? onSwipe;

  @override
  State<TouchPad> createState() => _TouchPadState();
}

class _Dot {
  _Dot(this.p, this.t);
  final Offset p;
  final int t; // мс
}

class _TouchPadState extends State<TouchPad> with TickerProviderStateMixin {
  static bool _used = false;
  static const double _step = 46;

  final Stopwatch _clock = Stopwatch()..start();
  final List<_Dot> _trail = [];
  Offset _acc = Offset.zero;
  Offset _total = Offset.zero;
  Offset? _tapAt;
  RKey? _flash;

  late final AnimationController _frame = AnimationController(vsync: this, duration: const Duration(seconds: 1));
  late final AnimationController _tapC = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final AnimationController _flashC = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void dispose() {
    _frame.dispose();
    _tapC.dispose();
    _flashC.dispose();
    super.dispose();
  }

  bool _has(RKey k) => widget.driver.supported.contains(k);

  void _fire(RKey k) {
    Haptics.select();
    widget.press(k);
    _flash = k;
    _flashC.forward(from: 0);
    if (!_used) setState(() => _used = true);
  }

  void _addDot(Offset p) {
    _trail.add(_Dot(p, _clock.elapsedMilliseconds));
    if (_trail.length > 40) _trail.removeAt(0);
    if (!_frame.isAnimating) _frame.repeat();
  }

  void _onPan(DragUpdateDetails d) {
    _addDot(d.localPosition);
    _acc += d.delta;
    var guard = 0;
    while ((_acc.dx.abs() > _step || _acc.dy.abs() > _step) && guard++ < 6) {
      if (_acc.dx.abs() > _acc.dy.abs()) {
        _fire(_acc.dx > 0 ? RKey.right : RKey.left);
        _acc = Offset(_acc.dx - _step * _acc.dx.sign, 0);
      } else {
        _fire(_acc.dy > 0 ? RKey.down : RKey.up);
        _acc = Offset(0, _acc.dy - _step * _acc.dy.sign);
      }
    }
  }

  Alignment _alignOf(RKey k) {
    switch (k) {
      case RKey.up:
        return const Alignment(0, -0.84);
      case RKey.down:
        return const Alignment(0, 0.84);
      case RKey.left:
        return const Alignment(-0.84, 0);
      case RKey.right:
        return const Alignment(0.84, 0);
      default:
        return Alignment.center;
    }
  }

  IconData _iconOf(RKey k) {
    switch (k) {
      case RKey.up:
        return Icons.keyboard_arrow_up_rounded;
      case RKey.down:
        return Icons.keyboard_arrow_down_rounded;
      case RKey.left:
        return Icons.keyboard_arrow_left_rounded;
      case RKey.right:
        return Icons.keyboard_arrow_right_rounded;
      case RKey.back:
        return Icons.undo_rounded;
      default:
        return Icons.circle_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = Pal.r(32);
    final pad = AspectRatio(
      aspectRatio: 1.05,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (d) {
          _acc = Offset.zero;
          _total = Offset.zero;
          _addDot(d.localPosition);
        },
        onPanUpdate: (d) {
          _total += d.delta;
          _onPan(d);
        },
        onPanEnd: (_) {
          final t = _total;
          if (t.distance < 30) return;
          final k = t.dx.abs() > t.dy.abs() ? (t.dx > 0 ? RKey.right : RKey.left) : (t.dy > 0 ? RKey.down : RKey.up);
          widget.onSwipe?.call(k);
        },
        onTapUp: (d) {
          _tapAt = d.localPosition;
          _tapC.forward(from: 0);
          _fire(RKey.ok);
        },
        onLongPress: () {
          Haptics.medium();
          _fire(RKey.back);
        },
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(r),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: Pal.dark
                  ? const [Color(0xFF1E1F24), Color(0xFF111215)]
                  : const [Color(0xFFFFFFFF), Color(0xFFF0F0F4)],
            ),
            border: Border.all(color: Pal.line, width: 0.8),
            boxShadow: Pal.dark ? null : const [BoxShadow(color: Color(0x14000000), blurRadius: 24, offset: Offset(0, 10))],
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_frame, _tapC]),
                  builder: (context, _) {
                    final now = _clock.elapsedMilliseconds;
                    _trail.removeWhere((d) => now - d.t > 450);
                    if (_trail.isEmpty && _frame.isAnimating && !_tapC.isAnimating) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && _trail.isEmpty) _frame.stop();
                      });
                    }
                    return CustomPaint(
                      painter: _PadPainter(
                        trail: List.of(_trail),
                        now: now,
                        tapAt: _tapAt,
                        tapT: _tapC.isAnimating ? _tapC.value : 1,
                        dot: Pal.text.withAlpha(Pal.dark ? 22 : 28),
                        accent: Pal.accentLight,
                      ),
                    );
                  },
                ),
              ),
              if (!_used)
                Center(
                  child: IgnorePointer(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.swipe_rounded, size: 40, color: Pal.faint),
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Text(
                            'Свайп — стрелки · тап — OK\nудержать — назад',
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: T.caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              AnimatedBuilder(
                animation: _flashC,
                builder: (context, _) {
                  final k = _flash;
                  if (k == null || !_flashC.isAnimating) return const SizedBox();
                  final t = _flashC.value;
                  return Align(
                    alignment: _alignOf(k),
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: math.sin(t * math.pi),
                        child: Transform.scale(
                          scale: 0.8 + 0.4 * t,
                          child: Icon(_iconOf(k), size: 44, color: Pal.accentLight),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );

    final keys = <Widget>[
      if (_has(RKey.back)) KeyBtn(icon: Icons.arrow_back_rounded, label: 'Назад', size: 54, onTap: () => _fire(RKey.back)),
      if (_has(RKey.home)) KeyBtn(icon: Icons.home_rounded, label: 'Домой', size: 54, onTap: () => _fire(RKey.home)),
      if (_has(RKey.menu)) KeyBtn(icon: Icons.menu_rounded, label: 'Меню', size: 54, onTap: () => _fire(RKey.menu)),
      if (_has(RKey.volDown)) KeyBtn(icon: Icons.volume_down_rounded, label: 'Тише', size: 54, onTap: () => _fire(RKey.volDown)),
      if (_has(RKey.volUp)) KeyBtn(icon: Icons.volume_up_rounded, label: 'Громче', size: 54, onTap: () => _fire(RKey.volUp)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pad,
        const SizedBox(height: 18),
        if (keys.isNotEmpty)
          Row(children: [for (final k in keys.take(5)) Expanded(child: Center(child: k))]),
      ],
    );
  }
}

class _PadPainter extends CustomPainter {
  _PadPainter({
    required this.trail,
    required this.now,
    required this.tapAt,
    required this.tapT,
    required this.dot,
    required this.accent,
  });
  final List<_Dot> trail;
  final int now;
  final Offset? tapAt;
  final double tapT;
  final Color dot;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    // сетка точек
    final dp = Paint()..color = dot;
    const gap = 24.0;
    for (var y = gap; y < size.height; y += gap) {
      for (var x = gap; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1.2, dp);
      }
    }
    // светящийся след пальца
    for (var i = 0; i < trail.length; i++) {
      final age = (now - trail[i].t) / 450.0;
      if (age >= 1) continue;
      final a = (1 - age);
      canvas.drawCircle(
        trail[i].p,
        10 + 16 * a,
        Paint()
          ..color = accent.withAlpha((60 * a * a).round())
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    if (trail.isNotEmpty) {
      canvas.drawCircle(trail.last.p, 7, Paint()..color = accent.withAlpha(200));
    }
    // волна от тапа
    final t = tapAt;
    if (t != null && tapT < 1) {
      canvas.drawCircle(
        t,
        14 + 70 * Curves.easeOutCubic.transform(tapT),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = accent.withAlpha(((1 - tapT) * 200).round()),
      );
      canvas.drawCircle(t, 12 * (1 - tapT), Paint()..color = accent.withAlpha(((1 - tapT) * 160).round()));
    }
  }

  @override
  bool shouldRepaint(covariant _PadPainter old) => true;
}

// ---------------- Крутилка громкости ----------------

/// Большой «алюминиевый» регулятор: крутите пальцем по кругу — громкость меняется
/// по щелчкам (с вибрацией), в центре — «Без звука».
class VolumeKnob extends StatefulWidget {
  const VolumeKnob({super.key, required this.driver, required this.send});
  final RemoteDriver driver;
  final Future<void> Function(RKey k) send;

  @override
  State<VolumeKnob> createState() => _VolumeKnobState();
}

class _VolumeKnobState extends State<VolumeKnob> {
  static const double _step = math.pi / 8; // щелчок каждые 22,5°
  double _angle = 0;
  double _acc = 0;
  double? _last;
  int _steps = 0;
  int _pending = 0;
  bool _pumping = false;
  bool _touched = false;

  bool _has(RKey k) => widget.driver.supported.contains(k);

  Future<void> _pump() async {
    if (_pumping) return;
    _pumping = true;
    try {
      while (_pending != 0 && mounted) {
        final up = _pending > 0;
        _pending += up ? -1 : 1;
        await widget.send(up ? RKey.volUp : RKey.volDown);
      }
    } finally {
      _pumping = false;
    }
  }

  void _click(int dir) {
    Haptics.select();
    _steps += dir;
    // не копим больше 6 щелчков — иначе громкость «догоняет» слишком долго
    _pending = (_pending + dir).clamp(-6, 6).toInt();
    _pump();
  }

  double _angleOf(Offset p, Size s) => math.atan2(p.dy - s.height / 2, p.dx - s.width / 2);

  @override
  Widget build(BuildContext context) {
    final canVol = _has(RKey.volUp) || _has(RKey.volDown);
    return LayoutBuilder(
      builder: (context, c) {
        final side = math.min(c.maxWidth, 320.0);
        final size = Size(side, side);
        return Column(
          children: [
            const SizedBox(height: 6),
            SizedBox(
              height: 40,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (w, a) => FadeTransition(
                  opacity: a,
                  child: ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(a), child: w),
                ),
                child: Text(
                  _touched ? (_steps > 0 ? '+$_steps' : '$_steps') : (canVol ? 'Громкость' : 'Нет кнопок громкости'),
                  key: ValueKey('$_touched$_steps'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _touched ? T.large.copyWith(fontSize: 32) : T.headline,
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: side,
              height: side,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: canVol
                    ? (d) {
                        _last = _angleOf(d.localPosition, size);
                        if (!_touched) setState(() => _touched = true);
                      }
                    : null,
                onPanUpdate: canVol
                    ? (d) {
                        final a = _angleOf(d.localPosition, size);
                        var delta = a - (_last ?? a);
                        if (delta > math.pi) delta -= 2 * math.pi;
                        if (delta < -math.pi) delta += 2 * math.pi;
                        _last = a;
                        setState(() => _angle += delta);
                        _acc += delta;
                        while (_acc.abs() >= _step) {
                          final dir = _acc > 0 ? 1 : -1;
                          _acc -= _step * dir;
                          _click(dir);
                        }
                      }
                    : null,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(size: size, painter: _TicksPainter(_angle, Pal.accentLight, Pal.text)),
                    // сам регулятор — «шлифованный алюминий», блики крутятся вместе с ним
                    Transform.rotate(
                      angle: _angle,
                      child: Container(
                        width: side * 0.72,
                        height: side * 0.72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: SweepGradient(
                            colors: Pal.dark
                                ? const [
                                    Color(0xFF2A2B30),
                                    Color(0xFF4A4B52),
                                    Color(0xFF232428),
                                    Color(0xFF3C3D43),
                                    Color(0xFF26272B),
                                    Color(0xFF494A50),
                                    Color(0xFF2A2B30),
                                  ]
                                : const [
                                    Color(0xFFE9E9EE),
                                    Color(0xFFFFFFFF),
                                    Color(0xFFD9D9E0),
                                    Color(0xFFF7F7FA),
                                    Color(0xFFDCDCE2),
                                    Color(0xFFFFFFFF),
                                    Color(0xFFE9E9EE),
                                  ],
                          ),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withAlpha(Pal.dark ? 140 : 40), blurRadius: 30, offset: const Offset(0, 14)),
                            BoxShadow(color: Colors.white.withAlpha(Pal.dark ? 10 : 160), blurRadius: 2, offset: const Offset(0, -1)),
                          ],
                          border: Border.all(color: Pal.line, width: 1),
                        ),
                        child: Align(
                          alignment: const Alignment(0, -0.8),
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: Pal.accentLight,
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(color: Pal.accentLight.withAlpha(160), blurRadius: 10)],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_has(RKey.mute))
                      Pressable(
                        onTap: () => widget.send(RKey.mute),
                        scale: 0.9,
                        child: Container(
                          width: side * 0.26,
                          height: side * 0.26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Pal.surface,
                            border: Border.all(color: Pal.line, width: 0.8),
                          ),
                          child: Icon(Icons.volume_off_rounded, color: Pal.text, size: side * 0.1),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                if (_has(RKey.volDown))
                  Expanded(child: Center(child: KeyBtn(icon: Icons.remove_rounded, label: 'Тише', onTap: () => _click(-1)))),
                if (_has(RKey.volUp))
                  Expanded(child: Center(child: KeyBtn(icon: Icons.add_rounded, label: 'Громче', onTap: () => _click(1)))),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _TicksPainter extends CustomPainter {
  _TicksPainter(this.angle, this.accent, this.ink);
  final double angle;
  final Color accent;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    const n = 48;
    final pointer = angle - math.pi / 2;
    for (var i = 0; i < n; i++) {
      final a = i / n * 2 * math.pi - math.pi / 2;
      var d = (a - pointer) % (2 * math.pi);
      if (d > math.pi) d -= 2 * math.pi;
      final near = math.max(0.0, 1 - d.abs() / 0.5); // подсветка рядом с указателем
      final long = i % 4 == 0;
      final p1 = c + Offset(math.cos(a), math.sin(a)) * (r - 4);
      final p2 = c + Offset(math.cos(a), math.sin(a)) * (r - (long ? 18 : 12));
      final paint = Paint()
        ..strokeWidth = long ? 2.4 : 1.6
        ..strokeCap = StrokeCap.round
        ..color = Color.lerp(ink.withAlpha(50), accent, near)!;
      canvas.drawLine(p1, p2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TicksPainter old) => old.angle != angle || old.accent != accent;
}
