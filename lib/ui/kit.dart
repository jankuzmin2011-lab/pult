// Оформление: цвета, тема и общие кнопки/карточки.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../drivers/driver.dart';

class Pal {
  static const Color bg = Color(0xFF0E0F1A);
  static const Color card = Color(0xFF1A1C30);
  static const Color card2 = Color(0xFF24274A);
  static const Color line = Color(0xFF2E3260);
  static const Color accent = Color(0xFF7C4DFF);
  static const Color blue = Color(0xFF448AFF);
  static const Color pink = Color(0xFFFF4081);
  static const Color red = Color(0xFFFF3D57);
  static const Color green = Color(0xFF00C853);
  static const Color orange = Color(0xFFFF9100);
  static const Color cyan = Color(0xFF00B8D4);
  static const Color muted = Color(0xFF9EA3CC);
  static const Color text = Color(0xFFF2F3FF);

  static const List<Color> gWifi = [Color(0xFF7C4DFF), Color(0xFF448AFF)];
  static const List<Color> gIr = [Color(0xFFFF3D57), Color(0xFFFF9100)];
  static const List<Color> gBt = [Color(0xFF2962FF), Color(0xFF00B8D4)];
  static const List<Color> gFun = [Color(0xFFFF4081), Color(0xFF7C4DFF)];
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Pal.accent, brightness: Brightness.dark);
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme.copyWith(primary: const Color(0xFFB39DFF), surface: Pal.bg),
    scaffoldBackgroundColor: Pal.bg,
  );
}

void snack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

void tap() => HapticFeedback.lightImpact();

/// Спросить текст у пользователя.
Future<String?> askText(BuildContext context, String title, String hint) async {
  final ctrl = TextEditingController();
  final r = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: Pal.card,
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

/// Карточка с закруглёнными углами.
class Box extends StatelessWidget {
  const Box({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16), this.color});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? Pal.card,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                tap();
                onTap!();
              },
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Большая цветная плитка на главном экране.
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
    return Material(
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: InkWell(
          onTap: () {
            tap();
            onTap();
          },
          child: LayoutBuilder(
            builder: (context, c) {
              final texts = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: Color(0xE6FFFFFF))),
                ],
              );
              if (c.maxHeight < 130) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Text(emoji, style: const TextStyle(fontSize: 30)),
                      const SizedBox(width: 14),
                      Expanded(child: texts),
                    ],
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 34)),
                    const Spacer(),
                    texts,
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(text,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Pal.text, letterSpacing: 0.2)),
    );
  }
}

/// Круглая кнопка пульта.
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
    final f = fg ?? (color == null ? Pal.text : Colors.white);
    final inner = text != null
        ? Text(text!, style: TextStyle(fontSize: size * 0.3, fontWeight: FontWeight.w800, color: f))
        : Icon(icon, color: f, size: size * 0.42);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: color ?? Pal.card2,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          elevation: 2,
          shadowColor: Colors.black,
          child: InkWell(
            onTap: () {
              tap();
              onTap();
            },
            child: SizedBox(width: size, height: size, child: Center(child: inner)),
          ),
        ),
        if (label != null) ...[
          const SizedBox(height: 4),
          Text(label!, style: const TextStyle(fontSize: 11, color: Pal.muted)),
        ],
      ],
    );
  }
}

/// Широкая кнопка с иконкой и подписью.
class WideBtn extends StatelessWidget {
  const WideBtn({super.key, required this.text, required this.onTap, this.icon, this.emoji, this.color});
  final String text;
  final IconData? icon;
  final String? emoji;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color == null ? Pal.text : Colors.white;
    return Material(
      color: color ?? Pal.card2,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          tap();
          onTap();
        },
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (emoji != null) Text(emoji!, style: const TextStyle(fontSize: 20)),
              if (icon != null) Icon(icon, color: fg, size: 22),
              if (emoji != null || icon != null) const SizedBox(width: 8),
              Flexible(
                child: Text(text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: fg)),
              ),
            ],
          ),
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
        icon = Icons.link_off;
      case ConnState.connecting:
        color = Pal.blue;
        title = 'Подключаюсь…';
        icon = Icons.sync;
      case ConnState.waitingApproval:
        color = Pal.orange;
        title = 'Подтверди на телевизоре';
        icon = Icons.touch_app;
      case ConnState.needCode:
        color = Pal.orange;
        title = 'Нужен код с экрана';
        icon = Icons.pin;
      case ConnState.connected:
        color = Pal.green;
        title = 'Готово к работе';
        icon = Icons.check_circle;
      case ConnState.error:
        color = Pal.red;
        title = 'Не получилось';
        icon = Icons.error_outline;
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Pal.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(110), width: 1.4),
      ),
      child: Row(
        children: [
          if (status.state == ConnState.connecting)
            SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: color))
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
            FilledButton.tonal(onPressed: onRetry, child: const Text('Подключиться')),
        ],
      ),
    );
  }
}
