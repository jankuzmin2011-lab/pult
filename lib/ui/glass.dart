// Настоящее «жидкое стекло» (преломление по краю, блик, размытие) — как в iOS.
// Есть запасные режимы: «простое стекло» и «без стекла» (экономия батареи).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import '../models.dart';
import 'kit.dart';

enum GlassMode { live, simple, off }

class GlassConfig {
  /// Живое стекло на некоторых телефонах «ломается» при прокрутке (серые пятна, обрезанные кнопки),
  /// поэтому везде рисуем аккуратные обычные кнопки — быстро и без глюков.
  static GlassMode get mode => GlassMode.off;

  static final LiquidGlassSettings _dark = LiquidGlassSettings.ios27RegularDark();
  static final LiquidGlassSettings _light = LiquidGlassSettings.ios27RegularLight();
  static LiquidGlassSettings get settings => Pal.dark ? _dark : _light;
  static LiquidGlassSettings settingsFor(bool dark) => dark ? _dark : _light;

  static LiquidGlassAppearance appearance([Color? tint, bool? dark]) {
    final d = dark ?? Pal.dark;
    if (tint == null) {
      return d ? const LiquidGlassAppearance.ios27RegularDark() : const LiquidGlassAppearance.ios27RegularLight();
    }
    return d ? LiquidGlassAppearance.ios27RegularDark(tint: tint) : LiquidGlassAppearance.ios27RegularLight(tint: tint);
  }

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
  const GlassLayer({super.key, required this.child, this.dark});
  final Widget child;

  /// Принудительно тёмное стекло (например, на цветной карточке).
  final bool? dark;

  @override
  Widget build(BuildContext context) {
    final m = GlassConfig.mode;
    if (m == GlassMode.off) return child;
    return LiquidGlassLayer(
      settings: GlassConfig.settingsFor(dark ?? Pal.dark),
      defaultAppearance: GlassConfig.appearance(null, dark),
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
    this.dark,
  });

  final bool? dark;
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
      final darkBox = dark == true && !Pal.dark;
      final under = darkBox ? const Color(0x33000000) : Pal.surface3;
      final base = t == null ? under : Color.alphaBlend(t.withAlpha(170), Pal.surface2);
      // В «квадратной» и «острой» форме круглые кнопки тоже становятся квадратными.
      final circle = oval && Pal.roundButtons;
      final double side = (width ?? height ?? 44.0) < (height ?? width ?? 44.0) ? (width ?? 44.0) : (height ?? width ?? 44.0);
      final rad = oval ? Pal.r(side * 0.3) : Pal.r(radius);
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: base,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(rad),
          border: Border.all(color: Pal.line, width: 0.8),
        ),
        child: child,
      );
    }
    final LiquidShape shape = oval ? const LiquidOval() : LiquidRoundedSuperellipse(borderRadius: radius);
    return LiquidGlass.auto(
      shape: shape,
      settings: GlassConfig.settingsFor(dark ?? Pal.dark),
      fake: m == GlassMode.simple,
      appearance: t == null && dark == null ? null : GlassConfig.appearance(t, dark),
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
        child: Center(child: Icon(icon, color: tint != null ? Colors.white : Pal.text, size: size * 0.46)),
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
                    color: Pal.fill,
                    borderRadius: BorderRadius.circular(Pal.r(18)),
                    boxShadow: Pal.dark ? null : const [BoxShadow(color: Color(0x1F000000), blurRadius: 8, offset: Offset(0, 2))],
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
                          // жирность одна и та же — буквы не «прыгают» при переключении
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOut,
                            style: TextStyle(
                              fontFamily: Pal.mono ? 'monospace' : 'Inter',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: i == index ? Pal.text : Pal.muted,
                            ),
                            child: Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis),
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
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOutQuint,
                  left: index * w + 5,
                  top: 5,
                  bottom: 5,
                  width: w - 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Pal.fill,
                      borderRadius: BorderRadius.circular(Pal.r(28)),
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
                              AnimatedScale(
                                scale: i == index ? 1.08 : 1.0,
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOutCubic,
                                child: Icon(items[i].$1, size: 24, color: i == index ? Pal.accentLight : Pal.text.withAlpha(210)),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                items[i].$2,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.fade,
                                style: TextStyle(
                                  fontSize: items.length > 4 ? 9.5 : 10.5,
                                  fontWeight: i == index ? FontWeight.w600 : FontWeight.w500,
                                  color: i == index ? Pal.accentLight : Pal.text.withAlpha(210),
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
