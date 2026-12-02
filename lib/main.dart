import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models.dart';
import 'screen/show_screen.dart';
import 'ui/home_pages.dart';
import 'ui/kit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Storage.instance.init();
  GlassConfig.warmUp();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
    statusBarIconBrightness: Brightness.light,
  ));
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Пульт',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      darkTheme: buildTheme(),
      themeMode: ThemeMode.dark,
      home: const Shell(),
    );
  }
}

/// Главная оболочка с нижним стеклянным меню.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  final Set<int> _built = {0};

  void _go(int i) {
    setState(() {
      _tab = i;
      _built.add(i);
    });
  }

  Widget _page(int i) {
    if (!_built.contains(i)) return const SizedBox();
    switch (i) {
      case 0:
        return HomePage(onGo: _go);
      case 1:
        return const DevicesPage();
      case 2:
        return const ShowScreen(embedded: true);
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
          body: IndexedStack(index: _tab, children: [for (var i = 0; i < 4; i++) _page(i)]),
          bottomNavigationBar: SafeArea(
            top: false,
            child: GlassNavBar(
              index: _tab,
              onTap: _go,
              items: const [
                (Icons.home_rounded, 'Главная'),
                (Icons.tv_rounded, 'Устройства'),
                (Icons.auto_awesome_rounded, 'Приколы'),
                (Icons.more_horiz_rounded, 'Ещё'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
