import 'package:flutter/material.dart';

import 'ir/ir.dart';
import 'models.dart';
import 'util/quick_power.dart';
import 'ui/category_pages.dart';
import 'ui/home_pages.dart';
import 'ui/kit.dart';
import 'ui/motion.dart';
import 'ui/secret_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Storage.instance.init();
  migrateSettings();
  IrBlaster.boost = Storage.instance.irBoost;
  QuickPower.load();
  ThemeCtl.apply();
  runApp(const MyApp());
}

/// Один раз после большого обновления дизайна: включаем новые настройки по умолчанию.
void migrateSettings() {
  final st = Storage.instance;
  if (st.design < 13) {
    // «Премиум»-дизайн (другой стиль можно выбрать в «Ещё»).
    st.style = 0;
  }
  if (st.design < 17) {
    // Строгий «элитный» вид: акцент «Шампань», если цвет ещё не выбирали.
    if (st.accent == 0) st.accent = Pal.champagne;
    st.design = 17;
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => ThemeCtl.apply();

  @override
  Widget build(BuildContext context) {
    // При смене темы всё приложение перерисовывается заново.
    return ValueListenableBuilder<int>(
      valueListenable: ThemeCtl.version,
      builder: (context, v, _) => MaterialApp(
        key: ValueKey('theme$v'),
        title: 'Пульт',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        themeMode: ThemeMode.light,
        home: const IntroSplash(child: Shell()),
        builder: (context, child) {
          // Очень крупный системный шрифт ломает плитки — ограничиваем разумными рамками.
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.12)),
            child: Stack(
              children: [
                child ?? const SizedBox(),
                const Positioned(top: 0, left: 0, right: 0, child: IrPulseOverlay()),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Главная оболочка: Проекторы · ТВ · Ещё (+ Секрет).
class Shell extends StatefulWidget {
  const Shell({super.key});


  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late int _tab = NavState.tab.clamp(0, Pal.ultra ? 3 : 2).toInt();
  late final Set<int> _built = {_tab};

  @override
  void initState() {
    super.initState();
    NavState.unlock.addListener(_onUnlock);
  }

  @override
  void dispose() {
    NavState.unlock.removeListener(_onUnlock);
    super.dispose();
  }

  void _onUnlock() {
    if (mounted) setState(() {});
  }

  void _go(int i) {
    setState(() {
      _tab = i;
      NavState.tab = i;
      _built.add(i);
    });
  }

  Widget _page(int i) {
    if (!_built.contains(i)) return const SizedBox();
    switch (i) {
      case 0:
        return const CategoryPage(cat: Cat.projector);
      case 1:
        return const CategoryPage(cat: Cat.tv);
      case 3:
        return const SecretPage();
      default:
        return const MorePage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: GlassConfig.version,
      builder: (context, v, _) => KeyedSubtree(
        key: ValueKey(v),
        child: Scaffold(
          extendBody: true,
          body: IndexedStack(
            index: _tab,
            children: [
              // Скрытые вкладки «спят»: их анимации не крутятся и не тратят батарею.
              for (var i = 0; i < (Pal.ultra ? 4 : 3); i++)
                TickerMode(enabled: i == _tab, child: TabReveal(active: i == _tab, child: _page(i))),
            ],
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: GlassNavBar(
              index: _tab,
              onTap: _go,
              items: [
                (Icons.cast_for_education_rounded, 'Проекторы'),
                (Icons.tv_rounded, 'ТВ'),
                (Icons.more_horiz_rounded, 'Ещё'),
                if (Pal.ultra) (Icons.terminal_rounded, 'Секрет'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
