// Настоящее «жидкое стекло» (преломление по краю, блик, размытие) — как в iOS.
// Есть запасные режимы: «простое стекло» и «без стекла» (экономия батареи).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import '../models.dart';
import 'kit.dart';

enum GlassMode { live, simple, off }

class GlassConfig {
  static GlassMode get mode {
    try {
      final s = Storage.instance;
      if (s.saver) return GlassMode.off;
      final i = s.glassMode;
      return GlassMode.values[i < 0 || i > 2 ? 0 : i];
    } catch (_) {
      return GlassMode.live;
    }
  }

  static final LiquidGlassSettings settings = LiquidGlassSettings.ios27RegularDark();

  /// Меняется, когда в настройках переключили стекло — экраны перерисовываются.
  static final ValueNotifier<int> version = ValueNotifier<int>(0);

  /// Загрузить шейдеры заранее (не обязательно, просто первый кадр красивее).
  static void warmUp() {
    try {
      unawaited(LiquidGlass.precache().catchError((Object _) {}));
    } catch (_) {}
  }
}

/// Общий «слой» для нескольких стеклянных кнопок рядом (дешевле для телефона).
/// В одном слое — не больше 16 стёкол.
class GlassLayer extends StatelessWidget {
  const GlassLayer({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final m = GlassConfig.mode;
    if (m == GlassMode.off) return child;
    return LiquidGlassLayer(
      settings: GlassConfig.settings,
      defaultAppearance: const LiquidGlassAppearance.ios27RegularDark(),
      fake: m == GlassMode.simple,
      child: child,
    );
  }
}

/// Одна стеклянная форма: круг или скруглённый прямоугольник.
class GlassShape extends StatelessWidget {
  const GlassShape({
    super.key,
    required this.child,
    this.radius = 24,
    this.oval = false,
    this.tint,
    this.width,
    this.height,
  });

  final Widget child;
  final double radius;
  final bool oval;
  final Color? tint;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final m = GlassConfig.mode;
    final t = tint;
    if (m == GlassMode.off) {
      final base = t == null ? Pal.surface3 : Color.alphaBlend(t.withAlpha(170), Pal.surface2);
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: base,
          shape: oval ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: oval ? null : BorderRadius.circular(radius),
          border: Border.all(color: const Color(0x22FFFFFF), width: 0.8),
        ),
        child: child,
      );
    }
    final LiquidShape shape = oval ? const LiquidOval() : LiquidRoundedSuperellipse(borderRadius: radius);
    return LiquidGlass.auto(
      shape: shape,
      settings: GlassConfig.settings,
      fake: m == GlassMode.simple,
      appearance: t == null ? null : LiquidGlassAppearance.ios27RegularDark(tint: t),
      child: SizedBox(width: width, height: height, child: child),
    );
  }
}

/// Круглая стеклянная кнопка (для шапки экрана).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({super.key, required this.icon, required this.onTap, this.size = 44, this.tint});
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.88,
      child: GlassShape(
        oval: true,
        width: size,
        height: size,
        tint: tint,
        child: Center(child: Icon(icon, color: Colors.white, size: size * 0.46)),
      ),
    );
  }
}

/// Переключатель-«капсула» (как в iOS): Пульт | Приколы.
class GlassSegmented extends StatelessWidget {
  const GlassSegmented({super.key, required this.labels, required this.index, required this.onChanged});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return GlassShape(
      radius: 22,
      height: 44,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth / labels.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                left: index * w + 4,
                top: 4,
                bottom: 4,
                width: w - 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0x2EFFFFFF),
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i == index) return;
                          Haptics.select();
                          onChanged(i);
                        },
                        child: Center(
                          child: Text(
                            labels[i],
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: i == index ? FontWeight.w600 : FontWeight.w500,
                              color: i == index ? Colors.white : Pal.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Нижнее меню: парящая стеклянная капсула (как в iOS).
class GlassNavBar extends StatelessWidget {
  const GlassNavBar({super.key, required this.index, required this.onTap, required this.items});
  final int index;
  final ValueChanged<int> onTap;
  final List<(IconData, String)> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
      child: GlassShape(
        radius: 34,
        height: 66,
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth / items.length;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 360),
                  curve: Curves.easeOutBack,
                  left: index * w + 5,
                  top: 5,
                  bottom: 5,
                  width: w - 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0x24FFFFFF),
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (i != index) Haptics.select();
                            onTap(i);
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(items[i].$1, size: 24, color: i == index ? Pal.accentLight : const Color(0xCCFFFFFF)),
                              const SizedBox(height: 2),
                              Text(
                                items[i].$2,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: i == index ? FontWeight.w600 : FontWeight.w500,
                                  color: i == index ? Pal.accentLight : const Color(0xCCFFFFFF),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
