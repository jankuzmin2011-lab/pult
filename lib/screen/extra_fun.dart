// Новые приколы на весь экран: бегущая строка, колесо удачи, кубик и монетка.
// Включите трансляцию экрана (iProjection / «Трансляция») — и они на проекторе.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/kit.dart';
import '../util/phone.dart';

/// Общая «рамка» для приколов на весь экран: ландшафт, без панелей, выход — назад или ✕.
class _FullFun extends StatefulWidget {
  const _FullFun({required this.child, this.bg = Colors.black});
  final Widget child;
  final Color bg;

  @override
  State<_FullFun> createState() => _FullFunState();
}

class _FullFunState extends State<_FullFun> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    Phone.keepScreenOn(true);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    Phone.keepScreenOn(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.bg,
      body: Stack(
        children: [
          Positioned.fill(child: widget.child),
          Positioned(
            top: 12,
            right: 12,
            child: SafeArea(
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Color(0x66FFFFFF), size: 28),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _open(BuildContext context, Widget w) =>
    Navigator.of(context).push(PageRouteBuilder<void>(pageBuilder: (_, __, ___) => w, transitionDuration: Duration.zero));

// ---------------- Бегущая строка ----------------

Future<void> openMarquee(BuildContext context) async {
  final text = await askText(context, 'Бегущая строка', 'Например: Урок отменяется!');
  if (text == null || !context.mounted) return;
  await _open(context, MarqueeScreen(text: text));
}

class MarqueeScreen extends StatefulWidget {
  const MarqueeScreen({super.key, required this.text});
  final String text;

  @override
  State<MarqueeScreen> createState() => _MarqueeScreenState();
}

class _MarqueeScreenState extends State<MarqueeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat();
  int _color = 0;
  static const _colors = [Color(0xFFFFD60A), Colors.white, Color(0xFFFF453A), Color(0xFF30D158), Color(0xFF64D2FF), Color(0xFFFF375F)];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _FullFun(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _color = (_color + 1) % _colors.length),
        child: LayoutBuilder(
          builder: (context, c) {
            final style = TextStyle(
              fontSize: c.maxHeight * 0.42,
              fontWeight: FontWeight.w800,
              color: _colors[_color],
              height: 1,
              letterSpacing: -1,
              fontFamily: 'InterDisplay',
            );
            final tp = TextPainter(text: TextSpan(text: widget.text, style: style), textDirection: TextDirection.ltr)..layout();
            final w = tp.width;
            return AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final x = c.maxWidth - (c.maxWidth + w) * _c.value;
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned(
                      left: x,
                      top: (c.maxHeight - tp.height) / 2,
                      child: Text(widget.text, maxLines: 1, softWrap: false, style: style),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

// ---------------- Колесо удачи ----------------

Future<void> openWheel(BuildContext context) async {
  final text = await askText(context, 'Колесо удачи', 'Варианты через запятую (или пусто — числа 1–10)');
  if (!context.mounted) return;
  final items = (text ?? '')
      .split(RegExp(r'[,;\n]'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  await _open(context, WheelScreen(items: items.length >= 2 ? items : [for (var i = 1; i <= 10; i++) '$i']));
}

class WheelScreen extends StatefulWidget {
  const WheelScreen({super.key, required this.items});
  final List<String> items;

  @override
  State<WheelScreen> createState() => _WheelScreenState();
}

class _WheelScreenState extends State<WheelScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  final Random _rnd = Random();
  double _from = 0;
  double _to = 0;
  String? _result;
  int _lastTick = -1;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onTick);
  }

  void _onTick() {
    final a = _angle;
    final seg = 2 * pi / widget.items.length;
    final i = (a / seg).floor();
    if (i != _lastTick) {
      _lastTick = i;
      HapticFeedback.selectionClick();
    }
  }

  double get _angle => _from + (_to - _from) * Curves.easeOutCubic.transform(_c.value);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _spin() {
    if (_c.isAnimating) return;
    final n = widget.items.length;
    final pick = _rnd.nextInt(n);
    final seg = 2 * pi / n;
    _from = _angle % (2 * pi);
    // стрелка сверху: нужный сектор должен оказаться под ней
    final target = -(pick * seg + seg / 2) - pi / 2;
    var to = target;
    while (to < _from + 2 * pi * 5) {
      to += 2 * pi;
    }
    _to = to;
    setState(() => _result = null);
    _c.forward(from: 0).whenComplete(() {
      HapticFeedback.heavyImpact();
      if (mounted) setState(() => _result = widget.items[pick]);
    });
  }

  @override
  Widget build(BuildContext context) {
    return _FullFun(
      bg: const Color(0xFF0B0C10),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _spin,
        child: LayoutBuilder(
          builder: (context, c) {
            final size = min(c.maxWidth, c.maxHeight) * 0.86;
            return Row(
              children: [
                Expanded(
                  child: Center(
                    child: SizedBox(
                      width: size,
                      height: size,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AnimatedBuilder(
                            animation: _c,
                            builder: (context, _) => Transform.rotate(
                              angle: _angle,
                              child: CustomPaint(size: Size(size, size), painter: _WheelPainter(widget.items)),
                            ),
                          ),
                          const Align(
                            alignment: Alignment.topCenter,
                            child: Icon(Icons.arrow_drop_down_rounded, size: 70, color: Colors.white),
                          ),
                          Container(
                            width: size * 0.16,
                            height: size * 0.16,
                            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: c.maxWidth * 0.34,
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Text(
                        _result ?? (_c.isAnimating ? '…' : 'Нажмите,\nчтобы крутить'),
                        key: ValueKey(_result ?? (_c.isAnimating ? 'a' : 'b')),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _result != null ? const Color(0xFFFFD60A) : const Color(0x99FFFFFF),
                          fontSize: _result != null ? c.maxHeight * 0.16 : c.maxHeight * 0.06,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'InterDisplay',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.items);
  final List<String> items;

  static const _colors = [
    Color(0xFFFF453A),
    Color(0xFFFF9F0A),
    Color(0xFFFFD60A),
    Color(0xFF30D158),
    Color(0xFF64D2FF),
    Color(0xFF0A84FF),
    Color(0xFF5E5CE6),
    Color(0xFFBF5AF2),
    Color(0xFFFF375F),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final center = Offset(r, r);
    final n = items.length;
    final seg = 2 * pi / n;
    for (var i = 0; i < n; i++) {
      final p = Paint()..color = _colors[i % _colors.length];
      canvas.drawArc(Rect.fromCircle(center: center, radius: r), i * seg, seg, true, p);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(i * seg + seg / 2);
      final tp = TextPainter(
        text: TextSpan(
          text: items[i].length > 14 ? '${items[i].substring(0, 13)}…' : items[i],
          style: TextStyle(color: Colors.black, fontSize: r * (n > 12 ? 0.07 : 0.1), fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: r * 0.7);
      tp.paint(canvas, Offset(r * 0.92 - tp.width, -tp.height / 2));
      canvas.restore();
    }
    canvas.drawCircle(center, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.03
      ..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) => old.items != items;
}

// ---------------- Кубик и монетка ----------------

class DiceScreen extends StatefulWidget {
  const DiceScreen({super.key});

  static Future<void> open(BuildContext context) => _open(context, const DiceScreen());

  @override
  State<DiceScreen> createState() => _DiceScreenState();
}

class _DiceScreenState extends State<DiceScreen> {
  final Random _rnd = Random();
  bool _coin = false;
  int _value = 6;
  bool _rolling = false;
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _roll() {
    if (_rolling) return;
    _rolling = true;
    var n = 0;
    _t = Timer.periodic(const Duration(milliseconds: 70), (t) {
      n++;
      HapticFeedback.selectionClick();
      setState(() => _value = _coin ? _rnd.nextInt(2) : 1 + _rnd.nextInt(6));
      if (n > 14) {
        t.cancel();
        _rolling = false;
        HapticFeedback.heavyImpact();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return _FullFun(
      bg: const Color(0xFF0B0C10),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _roll,
        child: LayoutBuilder(
          builder: (context, c) {
            final size = min(c.maxWidth, c.maxHeight) * 0.6;
            return Stack(
              children: [
                Center(
                  child: _coin
                      ? Container(
                          width: size,
                          height: size,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(colors: [Color(0xFFFFE07A), Color(0xFFC9951A)]),
                          ),
                          child: Text(
                            _value == 0 ? 'ОРЁЛ' : 'РЕШКА',
                            style: TextStyle(fontSize: size * 0.16, fontWeight: FontWeight.w900, color: const Color(0xFF5A3A00)),
                          ),
                        )
                      : SizedBox(width: size, height: size, child: CustomPaint(painter: _DicePainter(_value))),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 18,
                  child: Center(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _coin = !_coin;
                        _value = _coin ? 0 : 6;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        decoration: BoxDecoration(color: const Color(0x22FFFFFF), borderRadius: BorderRadius.circular(Pal.r(20))),
                        child: Text(_coin ? '🎲  Кубик' : '🪙  Монетка',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16)),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DicePainter extends CustomPainter {
  _DicePainter(this.v);
  final int v;

  @override
  void paint(Canvas canvas, Size s) {
    final rr = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(s.width * 0.18));
    canvas.drawRRect(rr, Paint()..color = Colors.white);
    final d = Paint()..color = const Color(0xFF111114);
    final r = s.width * 0.09;
    Offset p(double x, double y) => Offset(s.width * x, s.height * y);
    final spots = <int, List<Offset>>{
      1: [p(.5, .5)],
      2: [p(.27, .27), p(.73, .73)],
      3: [p(.27, .27), p(.5, .5), p(.73, .73)],
      4: [p(.27, .27), p(.73, .27), p(.27, .73), p(.73, .73)],
      5: [p(.27, .27), p(.73, .27), p(.5, .5), p(.27, .73), p(.73, .73)],
      6: [p(.27, .25), p(.73, .25), p(.27, .5), p(.73, .5), p(.27, .75), p(.73, .75)],
    };
    for (final o in spots[v] ?? const <Offset>[]) {
      canvas.drawCircle(o, r, d);
    }
  }

  @override
  bool shouldRepaint(covariant _DicePainter old) => old.v != v;
}

// ---------------- Дискотека фонариком ----------------

/// Мигает фонариком в ритм. Возвращает функцию «стоп».
class TorchDisco {
  static Timer? _t;
  static bool get running => _t != null;

  static void toggle() {
    if (_t != null) {
      stop();
      return;
    }
    var on = false;
    final rnd = Random();
    void tick() {
      on = !on;
      Phone.torch(on);
      _t = Timer(Duration(milliseconds: on ? 60 + rnd.nextInt(60) : 90 + rnd.nextInt(200)), tick);
    }

    tick();
  }

  static void stop() {
    _t?.cancel();
    _t = null;
    Phone.torch(false);
  }
}
