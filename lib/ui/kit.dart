// Дизайн-система: спокойный тёмный стиль как в банковских приложениях,
// карточки-списки, шрифт Inter и настоящее «жидкое стекло» для кнопок и меню.
import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoPageTransition;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../drivers/driver.dart';
import '../models.dart';
import 'glass.dart';
import 'motion.dart';
import 'styles.dart';

export 'glass.dart';
export 'styles.dart';
export 'motion.dart';

class Pal {
  /// Тёмная тема сейчас или светлая.
  static bool dark = true;

  /// Стиль: 0 — фирменный (обои как иконка), 1 — строгий, 2 — хакер.
  static int style = 0;
  static bool get hacker => style == 2;
  /// Жёлтых обоев больше нет — фирменный стиль теперь «Премиум» (чистый фон).
  static bool get yellowWall => false;

  /// Дополнительный стиль (Фембой, Аниме, Космос…) или null.
  static StyleDef? get def => style >= 3 && style - 3 < kStyles.length ? kStyles[style - 3] : null;

  /// Моноширинный шрифт заголовков и «>» перед ними.
  static bool get mono => hacker || (def?.mono ?? false);
  /// Секретная вкладка: стиль «Ультра хакер» или открыта секретным кодом.
  static bool secret = false;
  static bool get ultra => style == kUltraStyle || secret;

  /// Форма: 0 — круглая, 1 — обычная, 2 — квадратная, 3 — острая.
  static int shape = 1;

  /// Цвет акцента (0 — нейтральный).
  static int accentIdx = 0;

  /// Скорость анимаций: 0 — плавные, 1 — быстрые, 2 — выключены.
  static int motion = 0;

  /// Скругление углов с учётом выбранной формы.
  static double r(double base) => rFor(shape, base);

  static double rFor(int shape, double base) {
    switch (shape) {
      case 0:
        return base * 1.6;
      case 2:
        return base * 0.36;
      case 3:
        return math.min(base * 0.1, 2.5);
      default:
        return base;
    }
  }

  /// Строгие стили (Премиум, Строгий, Белый): всё одного цвета, без цветных подложек.
  static bool get strict => !hacker && (style <= 1 || style == 13);

  /// Круглые кнопки остаются круглыми только в «круглой» и «обычной» форме.
  static bool get roundButtons => shape <= 1;

  static const List<Color> accents = [
    Color(0x00000000),
    Color(0xFF0A84FF),
    Color(0xFF30D158),
    Color(0xFFFF9F0A),
    Color(0xFFBF5AF2),
    Color(0xFFFF375F),
    Color(0xFF64D2FF),
    Color(0xFFD4BC8C),
  ];
  static const List<String> accentNames = [
    'Нейтральный', 'Синий', 'Зелёный', 'Оранжевый', 'Фиолетовый', 'Розовый', 'Голубой', 'Шампань',
  ];

  /// Порядок в настройках: «Шампань» (благородное золото) первой.
  static const List<int> accentOrder = [7, 0, 1, 6, 2, 3, 4, 5];

  /// Индекс «Шампани»: подсвечивает только выбранное, кнопки остаются строгими.
  static const int champagne = 7;

  static Color? get _acc {
    if (accentIdx == champagne) return dark ? const Color(0xFFD4BC8C) : const Color(0xFF8A6A2C);
    return accentIdx > 0 && accentIdx < accents.length ? accents[accentIdx] : null;
  }

  static Color? get _accBrand => accentIdx == champagne ? null : _acc;

  static Color _p(int darkC, int lightC, int hackC) => Color(hacker ? hackC : (dark ? darkC : lightC));

  static Color get bg => def?.bg ?? _p(0xFF000000, 0xFFF2F2F7, 0xFF000000);
  static Color get surface => def?.surface ?? _p(0xFF111216, 0xFFFFFFFF, 0xFF06110A);
  static Color get surface2 => def?.surface2 ?? _p(0xFF1A1B21, 0xFFF0F0F4, 0xFF0B1A10);
  static Color get surface3 => def?.surface3 ?? _p(0xFF25262E, 0xFFE4E4EA, 0xFF132619);
  static Color get sheet => def?.surface ?? _p(0xFF141519, 0xFFF7F7FA, 0xFF07130C);
  static Color get card => def?.text.withAlpha(0x12) ?? _p(0x14FFFFFF, 0x0A000000, 0x1439FF88);
  static Color get card2 => def?.text.withAlpha(0x1C) ?? _p(0x1FFFFFFF, 0x12000000, 0x2239FF88);
  static Color get line => def?.text.withAlpha(0x1F) ?? _p(0x17FFFFFF, 0x1A000000, 0x2639FF88);

  /// Подсветка выбранного (на стекле).
  static Color get fill => def?.text.withAlpha(0x26) ?? _p(0x2EFFFFFF, 0x1A000000, 0x3339FF88);

  static Color get text => def?.text ?? _p(0xFFF5F5F7, 0xFF111114, 0xFFC9FFDB);
  static Color get muted => def?.muted ?? (yellowWall ? const Color(0xFF6A5A2C) : _p(0xFF8E8E93, 0xFF6C6C72, 0xFF5BAF78));
  static Color get faint => def?.faint ?? (yellowWall ? const Color(0xFFB9A56C) : _p(0xFF55555E, 0xFFB0B0B6, 0xFF2D6B43));

  /// Цвет ссылок и выбранного.
  /// Акцент по умолчанию — нейтральный (белый/чёрный): строго, без лишнего цвета.
  static Color get accentLight => def?.accent ?? (hacker ? const Color(0xFF39FF88) : (_acc ?? _p(0xFFF5F5F7, 0xFF111114, 0xFF39FF88)));

  /// Главные кнопки: жёлтые (на жёлтых обоях — чёрные, у хакера — зелёные).
  static Color get brand => def?.brand ?? (hacker ? const Color(0xFF39FF88) : (_accBrand ?? _p(0xFFF5F5F7, 0xFF111114, 0xFF39FF88)));

  /// Цвета плиток приколов.
  static const List<Color> tiles = [
    Color(0xFFFF453A),
    Color(0xFFFF9F0A),
    Color(0xFFFFD60A),
    Color(0xFF30D158),
    Color(0xFF00C7BE),
    Color(0xFF0A84FF),
    Color(0xFF5E5CE6),
    Color(0xFFBF5AF2),
    Color(0xFFFF375F),
    Color(0xFF64D2FF),
  ];

  /// Текст поверх цвета: чёрный на светлом, белый на тёмном.
  static Color on(Color c) => c.computeLuminance() > 0.45 ? Colors.black : Colors.white;

  static const Color accent = Color(0xFF0A84FF);
  static const Color blue = Color(0xFF0A84FF);
  static const Color green = Color(0xFF30D158);
  static const Color red = Color(0xFFFF453A);
  static const Color orange = Color(0xFFFF9F0A);
  static const Color yellow = Color(0xFFFFD60A);
  static const Color pink = Color(0xFFFF375F);
  static const Color cyan = Color(0xFF64D2FF);
  static const Color indigo = Color(0xFF5E5CE6);
  static const Color purple = Color(0xFFBF5AF2);

  // Пары цветов (тёмный → яркий). Последний цвет — «акцент» плитки.
  static const List<Color> gWifi = [Color(0xFF0B2547), Color(0xFF0A84FF)];
  static const List<Color> gIr = [Color(0xFF3D1210), Color(0xFFFF453A)];
  static const List<Color> gBt = [Color(0xFF0A2A36), Color(0xFF64D2FF)];
  static const List<Color> gFun = [Color(0xFF3A0F22), Color(0xFFFF375F)];
  static const List<Color> gPhone = [Color(0xFF0B3019), Color(0xFF30D158)];
  static const List<Color> gGold = [Color(0xFF3D2806), Color(0xFFFF9F0A)];
}

/// Какая вкладка открыта (чтобы после смены темы остаться на ней).
class NavState {
  static int tab = 0;

  /// Сигнал «секретная вкладка открылась» — нижнее меню перестраивается.
  static final ValueNotifier<int> unlock = ValueNotifier<int>(0);

  /// Прокрутка «Ещё» (чтобы после смены настроек не прыгать наверх).
  static double moreScroll = 0;
}

/// Переключение темы: светлая / тёмная / как в системе.
class ThemeCtl {
  static final ValueNotifier<int> version = ValueNotifier<int>(0);

  static bool _systemDark() =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;

  /// Пересчитать тему и перерисовать приложение.
  static void apply() {
    var mode = 0;
    var style = 0;
    try {
      mode = Storage.instance.themeMode;
      style = Storage.instance.style;
    } catch (_) {}
    final def = style >= 3 && style - 3 < kStyles.length ? kStyles[style - 3] : null;
    final dark = def?.dark ?? (style == 2 || mode == 2 || (mode == 0 && _systemDark()));
    var shape = 1, accent = 0, motion = 0;
    try {
      Pal.secret = Storage.instance.secretUnlocked;
      shape = Storage.instance.shape;
      accent = Storage.instance.accent;
      motion = Storage.instance.motion;
    } catch (_) {}
    final changed = dark != Pal.dark || style != Pal.style || shape != Pal.shape || accent != Pal.accentIdx || motion != Pal.motion;
    Pal.dark = dark;
    Pal.style = style;
    Pal.shape = shape;
    Pal.accentIdx = accent;
    Pal.motion = motion;
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    ));
    if (changed) version.value++;
  }
}

/// Стили текста.
class T {
  static String get _display => Pal.mono ? 'monospace' : 'InterDisplay';

  static TextStyle get large => TextStyle(
      fontFamily: _display, fontSize: 32, fontWeight: FontWeight.w600, letterSpacing: 0, height: 1.15, color: Pal.text);
  static TextStyle get title => TextStyle(
      fontFamily: _display, fontSize: 21, fontWeight: FontWeight.w600, letterSpacing: 0, height: 1.2, color: Pal.text);
  static TextStyle get headline => TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: 0, height: 1.25, color: Pal.text);
  static TextStyle get body => TextStyle(fontSize: 16, fontWeight: FontWeight.w500, letterSpacing: 0, height: 1.25, color: Pal.text);
  static TextStyle get sub => TextStyle(fontSize: 13.5, letterSpacing: 0.05, color: Pal.muted, height: 1.35);
  static TextStyle get caption => TextStyle(fontSize: 12, fontWeight: FontWeight.w500, letterSpacing: 0.1, color: Pal.muted);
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

// ---------- Эмодзи → аккуратные иконки ----------

const Map<String, IconData> _emojiIcons = {
  '❄️': Icons.ac_unit_rounded,
  '⬛': Icons.visibility_off_rounded,
  '🔌': Icons.input_rounded,
  '💻': Icons.laptop_rounded,
  '📼': Icons.videocam_rounded,
  '💾': Icons.usb_rounded,
  '🌐': Icons.lan_rounded,
  '🔁': Icons.swap_horiz_rounded,
  '🎰': Icons.shuffle_rounded,
  '↩️': Icons.undo_rounded,
  '▶️': Icons.play_arrow_rounded,
  '🖼️': Icons.image_rounded,
  '📐': Icons.aspect_ratio_rounded,
  '✨': Icons.auto_fix_high_rounded,
  '🎨': Icons.palette_rounded,
  '🙃': Icons.screen_rotation_rounded,
  '🙂': Icons.restart_alt_rounded,
  '🪞': Icons.flip_rounded,
  '↕️': Icons.swap_vert_rounded,
  '🔵': Icons.crop_square_rounded,
  '🌗': Icons.brightness_6_rounded,
  '🔍': Icons.zoom_in_rounded,
  '🔎': Icons.zoom_out_rounded,
  '🎯': Icons.center_focus_strong_rounded,
  '⏶': Icons.expand_less_rounded,
  '⏷': Icons.expand_more_rounded,
  '🔉': Icons.volume_down_rounded,
  '🔊': Icons.volume_up_rounded,
  '🔇': Icons.volume_off_rounded,
  '🔈': Icons.volume_mute_rounded,
  '⚡': Icons.power_settings_new_rounded,
  '⏻': Icons.power_settings_new_rounded,
  '🔑': Icons.key_rounded,
  '📷': Icons.photo_library_rounded,
  '🎬': Icons.movie_rounded,
  '✍️': Icons.text_fields_rounded,
  '⏱️': Icons.timer_rounded,
  '➕': Icons.add_rounded,
  '🧹': Icons.delete_sweep_rounded,
  '📡': Icons.wifi_rounded,
  '🔴': Icons.settings_remote_rounded,
  '📱': Icons.smartphone_rounded,
  '📲': Icons.phonelink_ring_rounded,
  '📺': Icons.tv_rounded,
  '📽️': Icons.videocam_rounded,
  '🎮': Icons.gamepad_rounded,
  '🔢': Icons.dialpad_rounded,
  '🎛️': Icons.tune_rounded,
  '⌨️': Icons.keyboard_rounded,
  '🔦': Icons.flashlight_on_rounded,
  '📳': Icons.vibration_rounded,
  '🔄': Icons.refresh_rounded,
  '🎲': Icons.casino_rounded,
  '⭐': Icons.star_rounded,
  '🔗': Icons.link_rounded,
  '⚙️': Icons.settings_rounded,
  '🌙': Icons.nightlight_round,
  '🔆': Icons.light_mode_rounded,
  '🎵': Icons.music_note_rounded,
  '💡': Icons.lightbulb_rounded,
  '🔙': Icons.arrow_back_rounded,
  '🏠': Icons.home_rounded,
};

IconData? emojiIcon(String? e) => e == null ? null : _emojiIcons[e];

/// Убирает эмодзи в начале заголовка («✨ Найдено» → «Найдено»).
String cleanTitle(String s) => s.replaceFirst(RegExp(r'^[^\p{L}\p{N}«"(]+', unicode: true), '');

/// Открыть секретную вкладку (секретный код или 7 нажатий в «Ещё»).
void unlockSecret(BuildContext context) {
  if (Pal.ultra) {
    Hud.show(context, icon: Icons.lock_open_rounded, text: 'Секретная вкладка уже открыта');
    return;
  }
  Storage.instance.secretUnlocked = true;
  Pal.secret = true;
  NavState.unlock.value++;
  Haptics.success();
  SecretReveal.show(context);
}

/// Текст без эмодзи (в сообщениях они выглядят «мультяшно»).
String noEmoji(String s) => s
    .replaceAll(RegExp(r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{FE0F}\u{200D}]', unicode: true), '')
    .replaceAll(RegExp(r'\s{2,}'), ' ')
    .replaceAllMapped(RegExp(r'\s+([.,!?…])'), (m) => m[1]!)
    .trim();

// ---------- Тема и фон ----------

class _SlideTransitions extends PageTransitionsBuilder {
  const _SlideTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return CupertinoPageTransition(
      primaryRouteAnimation: animation,
      secondaryRouteAnimation: secondaryAnimation,
      linearTransition: false,
      child: AppBackground(child: child),
    );
  }
}

ThemeData buildTheme() {
  final d = Pal.dark;
  final base = d ? const ColorScheme.dark() : const ColorScheme.light();
  final scheme = base.copyWith(
    primary: d ? Pal.brand : const Color(0xFF1C1C1E),
    onPrimary: d ? Colors.black : Colors.white,
    secondary: Pal.brand,
    onSecondary: Colors.black,
    secondaryContainer: d ? const Color(0xFF1B2B44) : const Color(0xFFDCEBFF),
    onSecondaryContainer: Pal.text,
    surface: Colors.transparent,
    onSurface: Pal.text,
    onSurfaceVariant: Pal.muted,
    surfaceContainerLowest: Pal.bg,
    surfaceContainerLow: Pal.surface,
    surfaceContainer: Pal.sheet,
    surfaceContainerHigh: Pal.surface2,
    surfaceContainerHighest: Pal.surface3,
    error: Pal.red,
    outline: Pal.line,
    outlineVariant: Pal.line,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: d ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: Pal.sheet,
    dividerColor: Pal.line,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Pal.card,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: _SlideTransitions(),
      TargetPlatform.iOS: _SlideTransitions(),
    }),
  );
}

/// Фон: почти чёрный с мягким светом сверху. Рисуется один раз.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child, this.tint});
  final Widget child;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: wallpaperFor(Pal.style, Pal.dark, tint)),
          ),
        ),
        child,
      ],
    );
  }
}

/// Обои для стиля (и для мини-превью в настройках).
CustomPainter wallpaperFor(int style, bool dark, [Color? tint]) {
  if (style == 2) return const _MatrixPainter();
  if (style == 0) return _StudioPainter(dark);
  if (style >= 3 && style - 3 < kStyles.length) return DoodleWallPainter(kStyles[style - 3]);
  return _BgPainter(tint ?? (dark ? const Color(0xFF2A4A78) : const Color(0xFF8FB8FF)), dark);
}

/// «Премиум»: ровный фон и еле заметный свет сверху, как в студии.
class _StudioPainter extends CustomPainter {
  const _StudioPainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s;
    c.drawRect(rect, Paint()..color = Pal.bg);
    c.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -1.25),
          radius: 1.1,
          colors: dark
              ? const [Color(0x1FFFFFFF), Color(0x08FFFFFF), Color(0x00FFFFFF)]
              : const [Color(0xFFFFFFFF), Color(0x66FFFFFF), Color(0x00FFFFFF)],
          stops: const [0, 0.45, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _StudioPainter old) => old.dark != dark;
}

class _BgPainter extends CustomPainter {
  const _BgPainter(this.tint, this.dark);
  final Color tint;
  final bool dark;

  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s;
    c.drawRect(rect, Paint()..color = Pal.bg);
    c.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.6, -1.15),
          radius: 1.25,
          colors: [tint.withAlpha(dark ? 150 : 110), tint.withAlpha(dark ? 40 : 30), tint.withAlpha(0)],
          stops: const [0, 0.45, 1],
        ).createShader(rect),
    );
    c.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(1.1, -0.55),
          radius: 0.9,
          colors: [tint.withAlpha(dark ? 70 : 50), tint.withAlpha(0)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _BgPainter old) => old.tint != tint || old.dark != dark;
}

/// Обои хакера: чёрный экран с зелёными столбиками символов.
class _MatrixPainter extends CustomPainter {
  const _MatrixPainter();

  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s;
    c.drawRect(rect, Paint()..color = Colors.black);
    c.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -1.2),
          radius: 1.2,
          colors: [Color(0x3339FF88), Color(0x0039FF88)],
        ).createShader(rect),
    );
    const chars = '01アイウエオカキクケコサシスセソ<>/\\{}[]#';
    final rnd = math.Random(3);
    const colW = 18.0;
    for (var x = 4.0; x < s.width; x += colW) {
      final len = 6 + rnd.nextInt(26);
      final start = rnd.nextDouble() * s.height * 0.8 - 100;
      final b = StringBuffer();
      for (var i = 0; i < len; i++) {
        b.writeln(chars[rnd.nextInt(chars.length)]);
      }
      final alpha = 18 + rnd.nextInt(40);
      final tp = TextPainter(
        text: TextSpan(
          text: b.toString(),
          style: TextStyle(fontFamily: 'monospace', fontSize: 14, height: 1.15, color: Color.fromARGB(alpha, 57, 255, 136)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(x, start));
    }
  }

  @override
  bool shouldRepaint(covariant _MatrixPainter old) => false;
}

// ---------- Общие функции ----------

void snack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(noEmoji(text), style: TextStyle(color: Pal.text, fontWeight: FontWeight.w500)),
      backgroundColor: Pal.surface3,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Pal.r(16))),
      duration: const Duration(seconds: 2),
    ));
}

InputDecoration fieldDecoration(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Pal.faint),
      filled: true,
      fillColor: Pal.surface2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(Pal.r(14)), borderSide: BorderSide.none),
    );

/// Спросить текст у пользователя.
Future<String?> askText(BuildContext context, String title, String hint) async {
  final ctrl = TextEditingController();
  final r = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: Pal.sheet,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Pal.r(28))),
      title: Text(title, style: T.headline),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: fieldDecoration(hint),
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
      // Строгий отклик: лёгкое затемнение и едва заметное уменьшение, без пружины.
      child: AnimatedOpacity(
        opacity: _down ? 0.72 : 1,
        duration: Duration(milliseconds: _down ? 70 : 220),
        curve: Curves.easeOut,
        child: AnimatedScale(
          scale: _down ? math.max(widget.scale, 0.96) : 1,
          duration: Duration(milliseconds: _down ? 90 : 240),
          curve: _down ? Curves.easeOut : kEase,
          child: widget.child,
        ),
      ),
    );
  }
}

// ---------- Карточки ----------

/// Карточка (сплошная, как в банковских приложениях).
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
    this.colors,
    this.tint,
  });
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final List<Color>? colors;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final cs = colors;
    final t = tint;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Pal.r(radius)),
        color: cs != null ? null : (t != null ? Color.alphaBlend(t.withAlpha(34), Pal.surface) : Pal.surface),
        gradient: cs == null
            ? null
            : LinearGradient(colors: [cs.first, Color.lerp(cs.first, cs.last, 0.55)!], begin: Alignment.bottomLeft, end: Alignment.topRight),
        border: Border.all(color: t != null ? t.withAlpha(60) : Pal.line, width: 0.7),
      ),
      child: child,
    );
  }
}

class Box extends StatelessWidget {
  const Box({super.key, required this.child, this.onTap, this.onLongPress, this.padding = const EdgeInsets.all(16), this.color});
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final card = Glass(padding: padding, tint: color, child: child);
    if (onTap == null && onLongPress == null) return card;
    return Pressable(onTap: onTap, onLongPress: onLongPress, scale: 0.98, child: card);
  }
}

/// Круглый значок с иконкой (как у операций в банке).
class IconBadge extends StatelessWidget {
  const IconBadge({super.key, this.icon, this.emoji, this.color = Pal.accent, this.size = 42, this.child});
  final IconData? icon;
  final String? emoji;
  final Color color;
  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final ic = icon ?? emojiIcon(emoji);
    Widget inner;
    if (child != null) {
      inner = child!;
    } else if (ic != null) {
      // строгий вид: иконки одного цвета; красный — только для «опасных» действий
      inner = Icon(ic, color: color == Pal.red ? Pal.red : Pal.text.withAlpha(225), size: size * 0.48);
    } else {
      inner = Text(emoji ?? '', style: TextStyle(fontSize: size * 0.48));
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Pal.fill,
        shape: Pal.roundButtons ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: Pal.roundButtons ? null : BorderRadius.circular(Pal.r(size * 0.3)),
      ),
      child: inner,
    );
  }
}

/// Строка списка (как в настройках iOS / в банке).
class Cell extends StatelessWidget {
  const Cell({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.emoji,
    this.color = Pal.accent,
    this.leading,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.chevron = true,
  });
  final String title;
  final String? subtitle;
  final IconData? icon;
  final String? emoji;
  final Color color;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final lead = leading ?? (icon != null || emoji != null ? IconBadge(icon: icon, emoji: emoji, color: color) : null);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                Haptics.tap();
                onTap!();
              },
        onLongPress: onLongPress == null
            ? null
            : () {
                Haptics.medium();
                onLongPress!();
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              if (lead != null) ...[lead, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.body),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, maxLines: 3, overflow: TextOverflow.ellipsis, style: T.sub),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              if (trailing == null && chevron && onTap != null)
                Icon(Icons.chevron_right_rounded, color: Pal.faint, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// Группа строк в одной карточке, с тонкими разделителями.
class Group extends StatelessWidget {
  const Group({super.key, required this.children, this.indent = 68});
  final List<Widget> children;
  final double indent;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) items.add(Divider(height: 0.6, thickness: 0.6, indent: indent, color: Pal.line));
      items.add(children[i]);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(Pal.r(22)),
      child: ColoredBox(color: Pal.surface, child: Column(mainAxisSize: MainAxisSize.min, children: items)),
    );
  }
}

/// Большой заголовок экрана (как в iOS) + стеклянные кнопки справа.
class LargeHeader extends StatelessWidget {
  const LargeHeader({super.key, required this.title, this.subtitle, this.actions = const [], this.leading});
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 0, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (subtitle != null) Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Pal.muted, fontSize: 15)),
                Row(
                  children: [
                    Flexible(child: Text(Pal.mono ? '> $title' : title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.large)),
                    if (Pal.mono) BlinkCursor(style: T.large),
                  ],
                ),
              ],
            ),
          ),
          if (actions.isNotEmpty) GlassLayer(child: Row(children: [for (final a in actions) Padding(padding: const EdgeInsets.only(left: 10), child: a)])),
        ],
      ),
    );
  }
}

/// Большая плитка-переход: значок, заголовок, подпись, стрелка.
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
      scale: 0.98,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Pal.surface,
          borderRadius: BorderRadius.circular(Pal.r(22)),
          border: Border.all(color: Pal.line, width: 0.7),
        ),
        child: Row(
          children: [
            IconBadge(emoji: emoji, color: colors.last, size: 46),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.headline),
                  const SizedBox(height: 2),
                  Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.sub),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Pal.faint),
          ],
        ),
      ),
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
    // Строгая подпись раздела: маленькие буквы с разрядкой, как в дорогих приложениях.
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 30, 4, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(cleanTitle(text).toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: Pal.mono ? 'monospace' : null,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: Pal.mono ? 0.5 : 1.8,
                  color: Pal.muted,
                )),
          ),
          if (action != null)
            GestureDetector(
              onTap: () {
                Haptics.select();
                onAction?.call();
              },
              child: Text(action!, maxLines: 1, style: TextStyle(color: Pal.accentLight, fontSize: 13.5, fontWeight: FontWeight.w500)),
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
    final c = color ?? Pal.text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: c.withAlpha(34), borderRadius: BorderRadius.circular(Pal.r(20))),
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c)),
    );
  }
}

/// Круглая кнопка пульта — настоящее жидкое стекло.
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
    // В строгих стилях кнопка не заливается цветом: цветной только значок.
    final strictColor = Pal.strict && color != null && fg == null;
    final f = fg ?? (strictColor ? color! : (color != null ? Pal.on(color!) : Pal.text));
    final inner = text != null
        ? Padding(
            padding: EdgeInsets.symmetric(horizontal: size * 0.12),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(text!, maxLines: 1, style: TextStyle(fontSize: size * 0.28, fontWeight: FontWeight.w600, color: f, letterSpacing: 0)),
            ),
          )
        : Icon(icon, color: f, size: size * 0.4);
    final c = strictColor ? null : color;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Pressable(
          onTap: onTap,
          scale: 0.96,
          child: GlassShape(
            oval: true,
            width: size,
            height: size,
            tint: c?.withAlpha(150),
            child: Center(child: inner),
          ),
        ),
        if (label != null) ...[
          const SizedBox(height: 6),
          SizedBox(
            width: size + 22,
            child: Text(label!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: Pal.muted, fontWeight: FontWeight.w500)),
          ),
        ],
      ],
    );
  }
}

/// Плитка управления (как в «Пункте управления» iOS): стекло, иконка, подпись.
class ControlTile extends StatelessWidget {
  const ControlTile({super.key, required this.label, required this.onTap, this.icon, this.emoji, this.color, this.height = 76});
  final String label;
  final IconData? icon;
  final String? emoji;
  final Color? color;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ic = icon ?? emojiIcon(emoji);
    // строгие стили: плитка не заливается цветом, цветной только значок
    final strictColor = Pal.strict && color != null;
    final c = strictColor ? null : color;
    return Pressable(
      onTap: onTap,
      scale: 0.97,
      child: GlassShape(
        radius: 20,
        height: height,
        tint: c?.withAlpha(120),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (ic != null)
                Icon(ic, color: strictColor ? color : (c != null ? Pal.on(c) : Pal.text), size: 22)
              else
                Text(emoji ?? '', style: const TextStyle(fontSize: 20)),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w500, color: c != null ? Pal.on(c) : Pal.text, letterSpacing: 0)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Сетка плиток по 2 в ряд. Стекло собирается в слои по 8 штук — так легче для телефона.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.columns = 2});
  final List<Widget> children;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            for (var j = 0; j < columns; j++) ...[
              if (j > 0) const SizedBox(width: 10),
              Expanded(child: i + j < children.length ? children[i + j] : const SizedBox()),
            ],
          ],
        ),
      ));
    }
    final chunks = <Widget>[];
    const perLayer = 4; // рядов в одном слое
    for (var i = 0; i < rows.length; i += perLayer) {
      chunks.add(GlassLayer(child: Column(children: rows.sublist(i, i + perLayer > rows.length ? rows.length : i + perLayer))));
    }
    return Column(children: chunks);
  }
}

/// Широкая кнопка. С цветом — главная (сплошная), без цвета — стеклянная.
class WideBtn extends StatelessWidget {
  const WideBtn({super.key, required this.text, required this.onTap, this.icon, this.emoji, this.color});
  final String text;
  final IconData? icon;
  final String? emoji;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ic = icon ?? emojiIcon(emoji);
    final c = color;
    final fc = c != null ? Pal.on(c) : Pal.text;
    final row = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (ic != null) ...[Icon(ic, color: fc, size: 21), const SizedBox(width: 8)],
        if (ic == null && emoji != null) ...[Text(emoji!, style: const TextStyle(fontSize: 18)), const SizedBox(width: 8)],
        Flexible(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: fc, letterSpacing: 0)),
        ),
      ],
    );
    if (c != null) {
      return Pressable(
        onTap: onTap,
        scale: 0.97,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(Pal.r(17))),
          child: row,
        ),
      );
    }
    return Pressable(
      onTap: onTap,
      scale: 0.97,
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Pal.surface2,
          borderRadius: BorderRadius.circular(Pal.r(17)),
          border: Border.all(color: Pal.line, width: 0.7),
        ),
        child: row,
      ),
    );
  }
}

/// Два элемента в ряд.
Widget pair(Widget a, Widget b) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)]),
    );

/// Состояние подключения: точка, текст, «Повторить».
class StatusBanner extends StatelessWidget {
  const StatusBanner({super.key, required this.status, required this.onRetry});
  final ConnStatus status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    late final Color color;
    late final String title;
    switch (status.state) {
      case ConnState.idle:
        color = Pal.muted;
        title = 'Не подключено';
      case ConnState.connecting:
        color = Pal.accentLight;
        title = 'Подключаюсь…';
      case ConnState.waitingApproval:
        color = Pal.orange;
        title = 'Подтвердите на телевизоре';
      case ConnState.needCode:
        color = Pal.orange;
        title = 'Нужен код с экрана';
      case ConnState.connected:
        color = Pal.green;
        title = 'Подключено';
      case ConnState.error:
        color = Pal.red;
        title = 'Не получилось подключиться';
    }
    final msg = noEmoji(cleanTitle(status.message));
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: Pal.surface,
        borderRadius: BorderRadius.circular(Pal.r(20)),
        border: Border.all(color: status.state == ConnState.error ? Pal.red.withAlpha(90) : Pal.line, width: 0.7),
      ),
      child: Row(
        children: [
          if (status.state == ConnState.connecting)
            SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: color))
          else
            Container(width: 10, height: 10, margin: const EdgeInsets.all(2), decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  layoutBuilder: (cur, prev) => Stack(alignment: Alignment.centerLeft, children: [...prev, if (cur != null) cur]),
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(position: Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(a), child: c),
                  ),
                  child: Text(title,
                      key: ValueKey(title),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Pal.text)),
                ),
                if (msg.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(msg, maxLines: 4, overflow: TextOverflow.ellipsis, style: T.sub),
                ],
              ],
            ),
          ),
          if (status.state == ConnState.error || status.state == ConnState.idle)
            TextButton(onPressed: onRetry, child: const Text('Повторить')),
        ],
      ),
    );
  }
}

// ---------- Устройства: цвет и значок ----------

Color deviceTint(Device d) {
  if (d.isProjector) return Pal.accent;
  switch (d.type) {
    case DeviceType.samsung:
      return Pal.indigo;
    case DeviceType.lg:
      return Pal.pink;
    case DeviceType.xiaomi:
      return Pal.orange;
    case DeviceType.androidTv:
      return Pal.green;
    case DeviceType.ir:
      return Pal.red;
    case DeviceType.bt:
      return Pal.cyan;
    case DeviceType.phone:
      return Pal.green;
    default:
      return Pal.accent;
  }
}

/// Значок устройства (проектор рисуем сами — в стандартных иконках его нет).
class DeviceIcon extends StatelessWidget {
  const DeviceIcon({super.key, required this.device, this.size = 22, this.color = Colors.white});
  final Device device;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final d = device;
    if (d.isProjector) return SizedBox(width: size, height: size, child: CustomPaint(painter: ProjectorGlyph(color)));
    IconData ic;
    switch (d.type) {
      case DeviceType.phone:
        ic = Icons.smartphone_rounded;
      case DeviceType.bt:
        ic = Icons.bluetooth_rounded;
      case DeviceType.ir:
        ic = Icons.settings_remote_rounded;
      case DeviceType.androidTv:
        ic = Icons.connected_tv_rounded;
      default:
        ic = Icons.tv_rounded;
    }
    return Icon(ic, size: size, color: color);
  }
}

class ProjectorGlyph extends CustomPainter {
  const ProjectorGlyph(this.color);
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final w = s.width;
    final h = s.height;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.085
      ..strokeCap = StrokeCap.round;
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.08, h * 0.30, w * 0.84, h * 0.42), Radius.circular(w * 0.12));
    c.drawRRect(body, p);
    c.drawCircle(Offset(w * 0.34, h * 0.51), w * 0.11, p);
    c.drawLine(Offset(w * 0.58, h * 0.45), Offset(w * 0.76, h * 0.45), p);
    c.drawLine(Offset(w * 0.22, h * 0.72), Offset(w * 0.22, h * 0.80), p);
    c.drawLine(Offset(w * 0.78, h * 0.72), Offset(w * 0.78, h * 0.80), p);
  }

  @override
  bool shouldRepaint(covariant ProjectorGlyph old) => old.color != color;
}


const Map<String, IconData> _funIcons = {
  '❄️': Icons.ac_unit_rounded, '🧊': Icons.ac_unit_rounded, '🥶': Icons.severe_cold_rounded,
  '🎞️': Icons.movie_filter_rounded, '🙃': Icons.screen_rotation_rounded, '🪞': Icons.flip_rounded,
  '🤸': Icons.rotate_right_rounded, '🌀': Icons.cyclone_rounded, '🔵': Icons.crop_square_rounded,
  '🖼️': Icons.image_rounded, '🚥': Icons.traffic_rounded, '⬛': Icons.visibility_off_rounded,
  '🙈': Icons.visibility_off_rounded, '🪩': Icons.nightlife_rounded, '⚡': Icons.flash_on_rounded,
  '🆘': Icons.sos_rounded, '🎨': Icons.palette_rounded, '🌗': Icons.brightness_6_rounded,
  '📐': Icons.aspect_ratio_rounded, '🎰': Icons.casino_rounded, '🔁': Icons.swap_horiz_rounded,
  '🔍': Icons.zoom_in_rounded, '🎯': Icons.blur_on_rounded, '📏': Icons.straighten_rounded,
  '✨': Icons.auto_fix_high_rounded, '👻': Icons.blur_circular_rounded, '🤧': Icons.sick_rounded,
  '😴': Icons.bedtime_rounded, '🥴': Icons.waves_rounded, '💓': Icons.monitor_heart_rounded,
  '🌊': Icons.waves_rounded, '🦎': Icons.color_lens_rounded, '📼': Icons.videocam_rounded,
  '🐢': Icons.slow_motion_video_rounded, '⛈️': Icons.thunderstorm_rounded, '🚁': Icons.rotate_90_degrees_cw_rounded,
  '🧭': Icons.explore_rounded, '👀': Icons.remove_red_eye_rounded, '🌓': Icons.contrast_rounded,
  '📡': Icons.wifi_off_rounded, '🤐': Icons.volume_off_rounded, '🌑': Icons.dark_mode_rounded,
  '💙': Icons.error_rounded, '🎬': Icons.movie_rounded, '🎵': Icons.music_note_rounded,
  '🎆': Icons.celebration_rounded, '😱': Icons.warning_amber_rounded, '🔄': Icons.restart_alt_rounded,
  '📢': Icons.campaign_rounded, '🫁': Icons.air_rounded, '😉': Icons.flare_rounded,
  '🎢': Icons.show_chart_rounded, '🚀': Icons.rocket_launch_rounded, '🧲': Icons.trending_up_rounded,
  '🐌': Icons.trending_down_rounded, '🔇': Icons.volume_off_rounded, '📺': Icons.live_tv_rounded,
  '🏓': Icons.sports_tennis_rounded, '🎲': Icons.casino_rounded, '⏸️': Icons.pause_rounded,
  '⏪': Icons.fast_rewind_rounded, '🏠': Icons.home_rounded, '💃': Icons.menu_open_rounded,
  '🫨': Icons.vibration_rounded, '🤪': Icons.shuffle_rounded, '😵': Icons.power_settings_new_rounded,
  '🦠': Icons.coronavirus_rounded, '💀': Icons.dangerous_rounded, '🔧': Icons.build_rounded,
  '🕵️': Icons.policy_rounded, '🚨': Icons.emergency_rounded, '🔎': Icons.zoom_in_map_rounded,
  '🛠️': Icons.settings_rounded, '⏰': Icons.alarm_rounded, '🎁': Icons.redeem_rounded,
  '🤫': Icons.volume_mute_rounded, '🔊': Icons.volume_up_rounded, '🎡': Icons.donut_large_rounded,
  '📷': Icons.photo_camera_rounded, '⭐': Icons.star_rounded, '😈': Icons.terminal_rounded,
};

/// Текст, который сам чуть уменьшается, если длинное слово не помещается
/// (вместо обрезки «Проектор настраивает…»).
class AutoText extends StatelessWidget {
  const AutoText(this.text,
      {super.key, required this.style, this.maxLines = 2, this.minScale = 0.72, this.textAlign = TextAlign.start});
  final String text;
  final TextStyle style;
  final int maxLines;
  final double minScale;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        if (!c.maxWidth.isFinite) {
          return Text(text, style: style, maxLines: maxLines, overflow: TextOverflow.ellipsis, textAlign: textAlign);
        }
        final scaler = MediaQuery.textScalerOf(context);
        final dir = Directionality.of(context);
        // мерить нужно тем же шрифтом, каким текст будет нарисован (с учётом темы)
        final eff = DefaultTextStyle.of(context).style.merge(style);
        final base = eff.fontSize ?? 14;
        final words = text.split(RegExp(r'[\s\-]+')).where((w) => w.isNotEmpty).toList();
        bool fits(TextStyle st) {
          for (final w in words) {
            final tp = TextPainter(text: TextSpan(text: w, style: st), textDirection: dir, textScaler: scaler, maxLines: 1)
              ..layout();
            final wide = tp.width > c.maxWidth;
            tp.dispose();
            if (wide) return false;
          }
          final tp = TextPainter(
              text: TextSpan(text: text, style: st), textDirection: dir, textScaler: scaler, maxLines: maxLines)
            ..layout(maxWidth: c.maxWidth);
          final over = tp.didExceedMaxLines;
          tp.dispose();
          return !over;
        }

        var size = base;
        var st = eff;
        while (size > base * minScale && !fits(st)) {
          size -= 0.5;
          st = eff.copyWith(fontSize: size);
        }
        return Text(text,
            style: style.copyWith(fontSize: size), maxLines: maxLines, overflow: TextOverflow.ellipsis, textAlign: textAlign);
      },
    );
  }
}

/// Иконка прикола (вместо эмодзи — строгая иконка).
IconData funIcon(String emoji) => _funIcons[emoji] ?? Icons.terminal_rounded;

/// Плитка прикола в цветах текущего стиля: иконка сверху, название снизу.
class FunTile extends StatelessWidget {
  const FunTile({super.key, required this.emoji, required this.label, this.color, required this.onTap, this.onLongPress});
  final String emoji;
  final String label;
  final Color? color; // не используется: плитки в цвет темы
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final a = Pal.accentLight;
    final strict = Pal.strict;
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      scale: 0.97,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 10, 11),
        decoration: BoxDecoration(
          color: strict ? Pal.surface : Color.alphaBlend(a.withAlpha(14), Pal.surface),
          borderRadius: BorderRadius.circular(Pal.r(Pal.mono ? 12 : 18)),
          border: Border.all(color: strict ? Pal.line : a.withAlpha(60), width: 0.7),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            strict
                ? Icon(funIcon(emoji), color: Pal.text.withAlpha(215), size: 22)
                : Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration:
                        BoxDecoration(color: a.withAlpha(34), borderRadius: BorderRadius.circular(Pal.r(Pal.mono ? 6 : 11))),
                    child: Icon(funIcon(emoji), color: a, size: 20),
                  ),
            AutoText(label,
                maxLines: 2,
                style: TextStyle(
                  color: Pal.text,
                  fontWeight: FontWeight.w500,
                  fontSize: Pal.mono ? 11.5 : 13,
                  height: 1.2,
                  letterSpacing: 0,
                  fontFamily: Pal.mono ? 'monospace' : null,
                )),
          ],
        ),
      ),
    );
  }
}

/// Сетка плиток приколов, 3 в ряд; цвета идут по кругу.
Widget funGrid(List<Widget> tiles) => GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 0.94,
      children: [for (var i = 0; i < tiles.length; i++) Appear(index: i, child: tiles[i])],
    );


// ---------------- Настоящие картинки устройств ----------------

/// Картинка-рендер, декодированная сразу в нужном размере (меньше памяти, быстрее).
Widget renderImage(BuildContext context, String path, {double? height, double? width, BoxFit fit = BoxFit.contain}) {
  final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 3.0;
  return RepaintBoundary(
    child: Image.asset(
      path,
      height: height,
      width: width,
      fit: fit,
      cacheHeight: height != null ? (height * dpr).round() : null,
      cacheWidth: height == null && width != null ? (width * dpr).round() : null,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
    ),
  );
}

/// 3D-рендер устройства (проектор, ультракороткофокусный проектор, телевизор) или null.
String? deviceRender(Device d) {
  if (d.type == DeviceType.phone || d.type == DeviceType.bt) return null;
  if (d.isProjector) {
    final b = '${d.extra['brand'] ?? ''} ${d.name}'.toLowerCase();
    if (d.type == DeviceType.epson || b.contains('epson')) return 'assets/renders/ust.webp';
    return 'assets/renders/projector.webp';
  }
  return 'assets/renders/tv.webp';
}

/// Картинка устройства: парит, вспыхивает при отправке сигнала и плавно
/// «перелетает» между экранами (Hero).
class DeviceStage extends StatelessWidget {
  const DeviceStage(
      {super.key, required this.device, this.height = 150, this.hero = false, this.float = true, this.reflect = false});
  final Device device;
  final double height;
  final bool hero;
  final bool float;

  /// Отражение под устройством, как на глянцевой витрине.
  final bool reflect;

  @override
  Widget build(BuildContext context) {
    final img = deviceRender(device);
    if (img == null) {
      return SizedBox(height: height, child: Center(child: DeviceIcon(device: device, size: height * 0.6, color: Pal.muted)));
    }
    Widget w = RenderStage(path: img, height: height, reflect: reflect);
    if (hero) {
      w = Hero(
        tag: 'dev-${device.id}',
        flightShuttleBuilder: (_, a, __, ___, ____) => Image.asset(img, fit: BoxFit.contain),
        child: w,
      );
    }
    return w;
  }
}

/// Пропорции рендеров: ширина/высота, где низ корпуса и где лежит тень.
class _RenderInfo {
  const _RenderInfo(this.aspect, this.bottom, this.cx, this.sw, this.sy, this.sh);
  final double aspect; // ширина / высота картинки
  final double bottom; // низ корпуса (доля высоты)
  final double cx, sw; // центр и ширина тени (доли ширины)
  final double sy, sh; // центр и высота тени (доли высоты)
}

const Map<String, _RenderInfo> _renders = {
  'assets/renders/projector.webp': _RenderInfo(1.801, 0.974, 0.53, 0.80, 0.93, 0.11),
  'assets/renders/ust.webp': _RenderInfo(1.839, 0.973, 0.53, 0.84, 0.93, 0.11),
  'assets/renders/tv.webp': _RenderInfo(1.346, 0.976, 0.54, 0.40, 0.975, 0.05),
};

/// «Витрина»: устройство, мягкая тень под ним и (по желанию) отражение на глянцевом полу.
class RenderStage extends StatelessWidget {
  const RenderStage({super.key, required this.path, required this.height, this.reflect = false});
  final String path;
  final double height;
  final bool reflect;

  @override
  Widget build(BuildContext context) {
    final info = _renders[path] ?? const _RenderInfo(1.7, 0.97, 0.5, 0.8, 0.93, 0.1);
    return LayoutBuilder(
      builder: (context, c) {
        var ih = reflect ? (height * 0.76).floorToDouble() : height;
        var iw = ih * info.aspect;
        if (c.maxWidth.isFinite && iw > c.maxWidth) {
          iw = c.maxWidth;
          ih = iw / info.aspect;
        }
        final yb = info.bottom * ih; // низ корпуса
        final rh = height - yb; // место под отражение
        final image = renderImage(context, path, height: ih);
        return SizedBox(
          height: height,
          child: Center(
            child: SizedBox(
              width: iw,
              height: height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // мягкая контактная тень
                  Positioned(
                    left: (info.cx - info.sw / 2) * iw,
                    width: info.sw * iw,
                    top: info.sy * ih - info.sh * ih / 2,
                    height: info.sh * ih,
                    child: CustomPaint(painter: _ContactShadow(Pal.dark ? 0.55 : 0.28)),
                  ),
                  if (reflect && rh > 4)
                    Positioned(
                      left: 0,
                      width: iw,
                      top: yb,
                      height: rh,
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (r) => const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x40FFFFFF), Color(0x00FFFFFF)],
                        ).createShader(r),
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.topCenter,
                            minHeight: ih,
                            maxHeight: ih,
                            minWidth: iw,
                            maxWidth: iw,
                            child: Transform.translate(
                              // зеркальная копия начинается ровно от низа корпуса
                              offset: Offset(0, -(1 - info.bottom) * ih),
                              child: Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.diagonal3Values(1, -1, 1),
                                child: image,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(left: 0, top: 0, width: iw, height: ih, child: image),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ContactShadow extends CustomPainter {
  _ContactShadow(this.strength);
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawOval(
      r.deflate(size.height * 0.18),
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, strength)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.height * 0.32),
    );
  }

  @override
  bool shouldRepaint(covariant _ContactShadow old) => old.strength != strength;
}
