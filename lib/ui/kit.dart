// Дизайн-система «жидкое стекло»: фон, стеклянные карточки, кнопки с откликом и вибрацией.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../drivers/driver.dart';
import '../models.dart';

class Pal {
  static const Color bg = Color(0xFF070A1C);
  static const Color sheet = Color(0xFF141832);
  static const Color card = Color(0x1AFFFFFF); // стекло
  static const Color card2 = Color(0x26FFFFFF); // стекло поплотнее
  static const Color line = Color(0x33FFFFFF);
  static const Color accent = Color(0xFF8B5CF6);
  static const Color blue = Color(0xFF3B82F6);
  static const Color pink = Color(0xFFEC4899);
  static const Color red = Color(0xFFF43F5E);
  static const Color green = Color(0xFF10B981);
  static const Color orange = Color(0xFFF59E0B);
  static const Color cyan = Color(0xFF06B6D4);
  static const Color muted = Color(0xFFA5ABD6);
  static const Color text = Color(0xFFF4F5FF);

  static const List<Color> gWifi = [Color(0xFF7C3AED), Color(0xFF2563EB)];
  static const List<Color> gIr = [Color(0xFFE11D48), Color(0xFFF97316)];
  static const List<Color> gBt = [Color(0xFF2563EB), Color(0xFF06B6D4)];
  static const List<Color> gFun = [Color(0xFFDB2777), Color(0xFF7C3AED)];
  static const List<Color> gPhone = [Color(0xFF059669), Color(0xFF10B981)];
  static const List<Color> gGold = [Color(0xFFB45309), Color(0xFFF59E0B)];
}

// ---------- Вибро-отклик ----------

class Haptics {
  static bool get _on {
    try {
      return Storage.instance.haptics;
    } catch (_) {
      return true;
    }
  }

  static void tap() {
    if (_on) HapticFeedback.lightImpact();
  }

  static void select() {
    if (_on) HapticFeedback.selectionClick();
  }

  static void medium() {
    if (_on) HapticFeedback.mediumImpact();
  }

  static void success() {
    if (!_on) return;
    HapticFeedback.mediumImpact();
    Future<void>.delayed(const Duration(milliseconds: 90), HapticFeedback.lightImpact);
  }

  static void error() {
    if (!_on) return;
    HapticFeedback.heavyImpact();
    Future<void>.delayed(const Duration(milliseconds: 120), HapticFeedback.heavyImpact);
  }
}

void tap() => Haptics.tap();

// ---------- Тема и фон ----------

class _GlassTransitions extends PageTransitionsBuilder {
  const _GlassTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.035), end: Offset.zero).animate(curved),
        child: AppBackground(child: child),
      ),
    );
  }
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Pal.accent, brightness: Brightness.dark);
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme.copyWith(
      primary: const Color(0xFFC4B5FD),
      surface: Colors.transparent,
      surfaceContainerHigh: Pal.sheet,
      surfaceContainer: Pal.sheet,
    ),
    scaffoldBackgroundColor: Colors.transparent,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: _GlassTransitions(),
      TargetPlatform.iOS: _GlassTransitions(),
    }),
  );
}

/// Тёмный градиент с мягкими цветными «пятнами». Рисуется один раз и кэшируется.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _BgPainter()))),
        child,
      ],
    );
  }
}

class _BgPainter extends CustomPainter {
  const _BgPainter();

  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s;
    c.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF070A1C), Color(0xFF120B33), Color(0xFF071A33)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect),
    );
    void orb(double x, double y, double r, Color color) {
      c.drawCircle(
        Offset(s.width * x, s.height * y),
        s.width * r,
        Paint()
          ..color = color
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 80),
      );
    }

    orb(0.1, 0.08, 0.45, const Color(0x667C3AED));
    orb(0.95, 0.3, 0.5, const Color(0x552563EB));
    orb(0.15, 0.78, 0.45, const Color(0x4406B6D4));
    orb(0.85, 0.95, 0.35, const Color(0x44DB2777));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------- Общие функции ----------

void snack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      duration: const Duration(seconds: 2),
    ));
}

/// Спросить текст у пользователя.
Future<String?> askText(BuildContext context, String title, String hint) async {
  final ctrl = TextEditingController();
  final r = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: Pal.sheet,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.pop(c, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Отмена')),
        FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('Готово')),
      ],
    ),
  );
  ctrl.dispose();
  if (r == null || r.isEmpty) return null;
  return r;
}

// ---------- Нажатие с «пружинкой» ----------

class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.95});
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: enabled ? () => _set(false) : null,
      onTap: widget.onTap == null
          ? null
          : () {
              Haptics.tap();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              _set(false);
              Haptics.medium();
              widget.onLongPress!();
            },
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

// ---------- Стекло ----------

class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.colors,
    this.tint,
  });
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final List<Color>? colors; // цветное стекло
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final cs = colors;
    final t = tint;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          colors: cs != null
              ? [cs.first.withAlpha(230), cs.last.withAlpha(200)]
              : t != null
                  ? [t.withAlpha(110), t.withAlpha(50)]
                  : const [Color(0x24FFFFFF), Color(0x0DFFFFFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: const Color(0x2EFFFFFF)),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: child,
    );
  }
}

/// Карточка (стекло). Если есть onTap — нажимается с пружинкой.
class Box extends StatelessWidget {
  const Box({super.key, required this.child, this.onTap, this.onLongPress, this.padding = const EdgeInsets.all(16), this.color});
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final glass = Glass(padding: padding, tint: color, child: child);
    if (onTap == null && onLongPress == null) return glass;
    return Pressable(onTap: onTap, onLongPress: onLongPress, scale: 0.97, child: glass);
  }
}

/// Большая цветная плитка.
class BigTile extends StatelessWidget {
  const BigTile({
    super.key,
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.onTap,
  });
  final String emoji;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, c) {
          final texts = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
              const SizedBox(height: 2),
              Text(subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: Color(0xE6FFFFFF))),
            ],
          );
          final small = c.maxHeight < 130;
          return Glass(
            colors: colors,
            padding: small ? const EdgeInsets.symmetric(horizontal: 16, vertical: 10) : const EdgeInsets.all(16),
            child: small
                ? Row(children: [
                    _EmojiBadge(emoji),
                    const SizedBox(width: 14),
                    Expanded(child: texts),
                    const Icon(Icons.chevron_right_rounded, color: Colors.white70),
                  ])
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [_EmojiBadge(emoji), const Spacer(), texts],
                  ),
          );
        },
      ),
    );
  }
}

class _EmojiBadge extends StatelessWidget {
  const _EmojiBadge(this.emoji);
  final String emoji;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0x2EFFFFFF),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Text(emoji, style: const TextStyle(fontSize: 24)),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(text,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Pal.text, letterSpacing: 0.2)),
          ),
          if (action != null)
            GestureDetector(
              onTap: () {
                Haptics.select();
                onAction?.call();
              },
              child: Text(action!, style: const TextStyle(color: Color(0xFFC4B5FD), fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}

/// Маленькая «таблетка»-метка.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: c.withAlpha(36),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withAlpha(70)),
      ),
      child: Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c)),
    );
  }
}

/// Круглая кнопка пульта (стекло).
class KeyBtn extends StatelessWidget {
  const KeyBtn({
    super.key,
    this.icon,
    this.text,
    this.label,
    required this.onTap,
    this.size = 62,
    this.color,
    this.fg,
  });
  final IconData? icon;
  final String? text;
  final String? label;
  final VoidCallback onTap;
  final double size;
  final Color? color;
  final Color? fg;

  @override
  Widget build(BuildContext context) {
    final f = fg ?? Colors.white;
    final inner = text != null
        ? Text(text!, style: TextStyle(fontSize: size * 0.3, fontWeight: FontWeight.w800, color: f))
        : Icon(icon, color: f, size: size * 0.42);
    final c = color;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Pressable(
          onTap: onTap,
          scale: 0.9,
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: c != null ? [c, Color.lerp(c, Colors.black, 0.25)!] : const [Color(0x33FFFFFF), Color(0x12FFFFFF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: const Color(0x38FFFFFF)),
              boxShadow: [
                BoxShadow(color: (c ?? Colors.black).withAlpha(c != null ? 90 : 60), blurRadius: 14, offset: const Offset(0, 6)),
              ],
            ),
            child: inner,
          ),
        ),
        if (label != null) ...[
          const SizedBox(height: 5),
          Text(label!, style: const TextStyle(fontSize: 11, color: Pal.muted, fontWeight: FontWeight.w600)),
        ],
      ],
    );
  }
}

/// Широкая кнопка (стекло или цвет).
class WideBtn extends StatelessWidget {
  const WideBtn({super.key, required this.text, required this.onTap, this.icon, this.emoji, this.color});
  final String text;
  final IconData? icon;
  final String? emoji;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color;
    return Pressable(
      onTap: onTap,
      scale: 0.96,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            colors: c != null ? [c, Color.lerp(c, Colors.black, 0.2)!] : const [Color(0x2BFFFFFF), Color(0x10FFFFFF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: const Color(0x30FFFFFF)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (emoji != null) Text(emoji!, style: const TextStyle(fontSize: 20)),
            if (icon != null) Icon(icon, color: Colors.white, size: 22),
            if (emoji != null || icon != null) const SizedBox(width: 8),
            Flexible(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Два элемента в ряд.
Widget pair(Widget a, Widget b) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)]),
    );

/// Плашка состояния подключения.
class StatusBanner extends StatelessWidget {
  const StatusBanner({super.key, required this.status, required this.onRetry});
  final ConnStatus status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    late final Color color;
    late final String title;
    late final IconData icon;
    switch (status.state) {
      case ConnState.idle:
        color = Pal.muted;
        title = 'Не подключено';
        icon = Icons.link_off_rounded;
      case ConnState.connecting:
        color = Pal.blue;
        title = 'Подключаюсь…';
        icon = Icons.sync_rounded;
      case ConnState.waitingApproval:
        color = Pal.orange;
        title = 'Подтверди на телевизоре';
        icon = Icons.touch_app_rounded;
      case ConnState.needCode:
        color = Pal.orange;
        title = 'Нужен код с экрана';
        icon = Icons.pin_rounded;
      case ConnState.connected:
        color = Pal.green;
        title = 'Подключено';
        icon = Icons.check_circle_rounded;
      case ConnState.error:
        color = Pal.red;
        title = 'Не получилось';
        icon = Icons.error_outline_rounded;
    }
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          colors: [color.withAlpha(55), color.withAlpha(18)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: color.withAlpha(110)),
      ),
      child: Row(
        children: [
          if (status.state == ConnState.connecting)
            SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: color))
          else
            Icon(icon, color: color, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: color)),
                if (status.message.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(status.message, style: const TextStyle(color: Pal.text, fontSize: 13.5)),
                ],
              ],
            ),
          ),
          if (status.state == ConnState.error || status.state == ConnState.idle)
            FilledButton.tonal(onPressed: onRetry, child: const Text('Повторить')),
        ],
      ),
    );
  }
}

/// Стеклянное нижнее меню.
class GlassNavBar extends StatelessWidget {
  const GlassNavBar({super.key, required this.index, required this.onTap, required this.items});
  final int index;
  final ValueChanged<int> onTap;
  final List<(IconData, String)> items;

  @override
  Widget build(BuildContext context) {
    final saver = Storage.instance.saver;
    final bar = Container(
      height: 68,
      decoration: BoxDecoration(
        color: saver ? const Color(0xF0141832) : const Color(0x99141832),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0x2EFFFFFF)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Haptics.select();
                  onTap(i);
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutBack,
                      padding: EdgeInsets.symmetric(horizontal: i == index ? 16 : 0, vertical: 4),
                      decoration: BoxDecoration(
                        color: i == index ? const Color(0x338B5CF6) : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(items[i].$1, color: i == index ? Colors.white : Pal.muted, size: 24),
                    ),
                    const SizedBox(height: 3),
                    Text(items[i].$2,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: i == index ? FontWeight.w800 : FontWeight.w500,
                            color: i == index ? Colors.white : Pal.muted)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: saver
            ? bar
            : BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: bar),
      ),
    );
  }
}
