import 'package:flutter/material.dart';

import 'models.dart';
import 'phone/receiver_screen.dart';
import 'screen/show_screen.dart';
import 'ui/add_wifi_screen.dart';
import 'ui/bt_setup_screen.dart';
import 'ui/ir_setup_screen.dart';
import 'ui/kit.dart';
import 'ui/remote_screen.dart';
import 'util/scanner.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Storage.instance.init();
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
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Device> get _devices => Storage.instance.devices;

  @override
  void initState() {
    super.initState();
    NetScan.instance.scan();
  }

  Future<void> _quickAdd(FoundDevice f) async {
    final d = Device(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: f.name,
      ip: f.ip,
      type: f.type,
    );
    await Storage.instance.add(d);
    if (!mounted) return;
    setState(() {});
    _open(d);
  }

  Widget _nearby() {
    final net = NetScan.instance;
    return ValueListenableBuilder<List<FoundDevice>>(
      valueListenable: net.found,
      builder: (context, found, _) {
        final fresh = found.where((f) => !_devices.any((d) => d.ip == f.ip)).toList();
        return ValueListenableBuilder<double?>(
          valueListenable: net.progress,
          builder: (context, p, _) {
            if (fresh.isEmpty && p == null) return const SizedBox();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(child: SectionTitle('✨ Найдено рядом')),
                    if (p != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text('ищу ${(p * 100).round()}%', style: const TextStyle(color: Pal.muted)),
                      ),
                  ],
                ),
                for (final f in fresh)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Box(
                      color: const Color(0xFF1E2A4A),
                      onTap: () => _quickAdd(f),
                      child: Row(
                        children: [
                          Text(f.type.isWifiProjector ? '📽️' : '📺', style: const TextStyle(fontSize: 28)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(f.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                                Text(f.ip, style: const TextStyle(color: Pal.muted, fontSize: 12)),
                              ],
                            ),
                          ),
                          const Icon(Icons.add_circle, color: Pal.green, size: 30),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _add(Widget screen) async {
    final d = await Navigator.of(context).push<Device>(MaterialPageRoute(builder: (_) => screen));
    if (d == null) return;
    await Storage.instance.add(d);
    if (!mounted) return;
    setState(() {});
    _open(d);
  }

  void _open(Device d) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => RemoteScreen(device: d))).then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _menu(Device d) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Pal.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Text('${d.emoji} ${d.name}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Переименовать'),
              onTap: () => Navigator.pop(c, 'rename'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Pal.red),
              title: const Text('Удалить', style: TextStyle(color: Pal.red)),
              onTap: () => Navigator.pop(c, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'rename') {
      final name = await askText(context, 'Новое название', d.name);
      if (name == null) return;
      d.name = name;
      await Storage.instance.save();
    } else if (action == 'delete') {
      await Storage.instance.remove(d);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
          children: [
            const Text('Мой пульт', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Pal.text)),
            const SizedBox(height: 4),
            const Text('Телевизоры и проекторы: Wi-Fi, ИК и Bluetooth', style: TextStyle(color: Pal.muted)),
            const SizedBox(height: 18),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.08,
              children: [
                BigTile(
                  emoji: '📡',
                  title: 'Wi-Fi',
                  subtitle: 'Найти телевизор или проектор в сети',
                  colors: Pal.gWifi,
                  onTap: () => _add(const AddWifiScreen()),
                ),
                BigTile(
                  emoji: '🔴',
                  title: 'ИК-пульт',
                  subtitle: 'Как обычный пульт, без интернета',
                  colors: Pal.gIr,
                  onTap: () => _add(const IrSetupScreen()),
                ),
                BigTile(
                  emoji: '🔵',
                  title: 'Bluetooth',
                  subtitle: 'Телефон станет пультом и клавиатурой',
                  colors: Pal.gBt,
                  onTap: () => _add(const BtSetupScreen()),
                ),
                BigTile(
                  emoji: '😂',
                  title: 'Приколы',
                  subtitle: 'Картинки и звуки на экран',
                  colors: Pal.gFun,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShowScreen())),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 84,
              child: BigTile(
                emoji: '📲',
                title: 'Принимать приколы',
                subtitle: 'Открой на телефоне друга — и шли ему пуки, картинки, вибрацию',
                colors: const [Color(0xFF00897B), Color(0xFF43A047)],
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReceiverScreen())),
              ),
            ),
            _nearby(),
            const SectionTitle('Мои устройства'),
            if (_devices.isEmpty)
              const Box(
                child: Text(
                  'Пока пусто. Нажми на плитку выше:\n'
                  '📡 Wi-Fi — для умных телевизоров и проекторов в сети,\n'
                  '🔴 ИК — для любой техники с обычным пультом,\n'
                  '🔵 Bluetooth — для Android TV и приставок.',
                  style: TextStyle(height: 1.5),
                ),
              ),
            for (final d in _devices)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Box(
                  onTap: () => _open(d),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(color: Pal.card2, borderRadius: BorderRadius.circular(16)),
                        alignment: Alignment.center,
                        child: Text(d.emoji, style: const TextStyle(fontSize: 26)),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text(d.ip.isEmpty ? d.type.title : '${d.type.title} • ${d.ip}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Pal.muted, fontSize: 12.5)),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Pal.card2, borderRadius: BorderRadius.circular(10)),
                        child: Text(d.via, style: const TextStyle(fontSize: 11.5, color: Pal.muted)),
                      ),
                      IconButton(onPressed: () => _menu(d), icon: const Icon(Icons.more_vert)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
