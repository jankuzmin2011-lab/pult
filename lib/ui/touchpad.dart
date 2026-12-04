// Тачпад как у пульта Apple TV: свайп — стрелки, тап — OK, удержание — «Назад».
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../drivers/driver.dart';
import 'kit.dart';
import 'pads.dart' show KeyPress;

class TouchPad extends StatefulWidget {
  const TouchPad({super.key, required this.driver, required this.press});
  final RemoteDriver driver;
  final KeyPress press;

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
          _addDot(d.localPosition);
        },
        onPanUpdate: _onPan,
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
