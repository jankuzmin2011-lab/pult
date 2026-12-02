// Главная (как в банке), «Устройства» и «Ещё».
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../drivers/driver.dart';
import '../drivers/phone_driver.dart';
import '../models.dart';
import '../phone/receiver_screen.dart';
import '../screen/sounds.dart';
import '../util/scanner.dart';
import 'add_wifi_screen.dart';
import 'drivers_factory.dart';
import 'kit.dart';
import 'remote_screen.dart';

List<Color> deviceColors(Device d) {
  if (d.isProjector) return const [Color(0xFF1E3A8A), Color(0xFF2563EB)];
  switch (d.type) {
    case DeviceType.samsung:
      return const [Color(0xFF0F172A), Color(0xFF1D4ED8)];
    case DeviceType.lg:
      return const [Color(0xFF9D174D), Color(0xFFDB2777)];
    case DeviceType.xiaomi:
      return const [Color(0xFFC2410C), Color(0xFFF97316)];
    case DeviceType.androidTv:
      return const [Color(0xFF065F46), Color(0xFF10B981)];
    case DeviceType.ir:
      return Pal.gIr;
    case DeviceType.bt:
      return Pal.gBt;
    case DeviceType.phone:
      return Pal.gPhone;
    default:
      return Pal.gWifi;
  }
}

/// Открыть пульт устройства.
Future<void> openDevice(BuildContext context, Device d) async {
  Storage.instance.lastDeviceId = d.id;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RemoteScreen(device: d)));
}

/// «Подключить»: один экран для всего.
Future<void> connectFlow(BuildContext context) async {
  final d = await Navigator.of(context).push<Device>(MaterialPageRoute(builder: (_) => const AddWifiScreen()));
  if (d == null || !context.mounted) return;
  await Storage.instance.add(d);
  Storage.instance.log('➕', 'Добавлено: ${d.name}');
  Haptics.success();
  if (context.mounted) await openDevice(context, d);
}

/// Карточка устройства в стиле банковской карты.
class DeviceCard extends StatelessWidget {
  const DeviceCard({super.key, required this.device, this.onTap, this.onMenu});
  final Device device;
  final VoidCallback? onTap;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final d = device;
    return Pressable(
      onTap: onTap,
      onLongPress: onMenu,
      scale: 0.97,
      child: Glass(
        colors: deviceColors(d),
        radius: 28,
        padding: const EdgeInsets.all(18),
        child: Stack(
          children: [
            Positioned(
              right: -10,
              bottom: -26,
              child: Text(d.emoji, style: const TextStyle(fontSize: 96, color: Color(0x33FFFFFF))),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Pill(d.via, color: Colors.white),
                    const Spacer(),
                    if (onMenu != null)
                      GestureDetector(
                        onTap: onMenu,
                        child: const Icon(Icons.more_horiz_rounded, color: Colors.white70),
                      ),
                  ],
                ),
                const Spacer(),
                Text(d.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: Colors.white)),
                const SizedBox(height: 4),
                Text(d.ip.isEmpty ? d.type.title : '${d.type.title}  •  ${d.ip}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Color(0xDDFFFFFF))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> deviceMenu(BuildContext context, Device d, VoidCallback changed) async {
  final action = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Pal.sheet,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Pal.line, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 12),
          Text('${d.emoji} ${d.name}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          ListTile(leading: const Icon(Icons.open_in_new_rounded), title: const Text('Открыть пульт'), onTap: () => Navigator.pop(c, 'open')),
          ListTile(leading: const Icon(Icons.edit_rounded), title: const Text('Переименовать'), onTap: () => Navigator.pop(c, 'rename')),
          ListTile(
            leading: const Icon(Icons.delete_outline_rounded, color: Pal.red),
            title: const Text('Удалить', style: TextStyle(color: Pal.red)),
            onTap: () => Navigator.pop(c, 'delete'),
          ),
        ],
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  if (action == 'open') {
    await openDevice(context, d);
  } else if (action == 'rename') {
    final name = await askText(context, 'Новое название', d.name);
    if (name == null) return;
    d.name = name;
    await Storage.instance.save();
  } else if (action == 'delete') {
    await Storage.instance.remove(d);
    Haptics.medium();
  }
  changed();
}

// =================== Главная ===================

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.onGo});
  final ValueChanged<int> onGo;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final AudioPlayer _audio = AudioPlayer();
  final Random _rnd = Random();
  final PageController _cards = PageController(viewportFraction: 0.88);

  List<Device> get _devices => Storage.instance.devices;

  @override
  void initState() {
    super.initState();
    Storage.instance.rev.addListener(_changed);
    NetScan.instance.scan();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    Storage.instance.rev.removeListener(_changed);
    _audio.dispose();
    _cards.dispose();
    super.dispose();
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 5) return 'Доброй ночи';
    if (h < 12) return 'Доброе утро';
    if (h < 18) return 'Добрый день';
    return 'Добрый вечер';
  }

  Future<void> _quickFart() async {
    final s = fartFx[_rnd.nextInt(fartFx.length)];
    Haptics.medium();
    await _audio.stop();
    await _audio.play(BytesSource(cachedWav(s)));
    Storage.instance.log('💨', '${s.title} (на телефоне)');
  }

  Future<void> _quickAdd(FoundDevice f) async {
    final d = Device(id: DateTime.now().microsecondsSinceEpoch.toString(), name: f.name, ip: f.ip, type: f.type);
    await Storage.instance.add(d);
    Storage.instance.log('➕', 'Добавлено: ${d.name}');
    Haptics.success();
    if (!mounted) return;
    setState(() {});
    await openDevice(context, d);
    if (mounted) setState(() {});
  }

  Widget _action(String emoji, String label, VoidCallback onTap, {List<Color>? colors}) {
    return Pressable(
      onTap: onTap,
      scale: 0.9,
      child: Column(
        children: [
          Glass(
            radius: 22,
            colors: colors,
            padding: EdgeInsets.zero,
            child: SizedBox(width: 60, height: 60, child: Center(child: Text(emoji, style: const TextStyle(fontSize: 26)))),
          ),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 11.5, color: Pal.muted, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _cardsCarousel() {
    if (_devices.isEmpty) {
      return SizedBox(
        height: 190,
        child: Pressable(
          onTap: () async {
            await connectFlow(context);
            if (mounted) setState(() {});
          },
          scale: 0.97,
          child: Glass(
            colors: Pal.gWifi,
            radius: 28,
            padding: const EdgeInsets.all(20),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('✨', style: TextStyle(fontSize: 34)),
                Spacer(),
                Text('Подключи первое устройство',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: Colors.white)),
                SizedBox(height: 4),
                Text('Телевизор, проектор или телефон друга — в одно касание',
                    style: TextStyle(color: Color(0xDDFFFFFF))),
              ],
            ),
          ),
        ),
      );
    }
    return SizedBox(
      height: 190,
      child: PageView.builder(
        controller: _cards,
        padEnds: false,
        itemCount: _devices.length + 1,
        onPageChanged: (_) => Haptics.select(),
        itemBuilder: (context, i) {
          if (i == _devices.length) {
            return Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Pressable(
                onTap: () async {
                  await connectFlow(context);
                  if (mounted) setState(() {});
                },
                child: const Glass(
                  radius: 28,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_circle_outline_rounded, size: 44, color: Colors.white),
                        SizedBox(height: 8),
                        Text('Подключить ещё', style: TextStyle(fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }
          final d = _devices[i];
          return Padding(
            padding: const EdgeInsets.only(right: 12),
            child: DeviceCard(
              device: d,
              onTap: () async {
                await openDevice(context, d);
                if (mounted) setState(() {});
              },
              onMenu: () => deviceMenu(context, d, () {
                if (mounted) setState(() {});
              }),
            ),
          );
        },
      ),
    );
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
                SectionTitle(p != null ? '✨ Ищу рядом… ${(p * 100).round()}%' : '✨ Найдено рядом'),
                if (p != null && fresh.isEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(value: p, minHeight: 6),
                  ),
                for (final f in fresh)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Box(
                      onTap: () => _quickAdd(f),
                      child: Row(
                        children: [
                          Text(f.type.isWifiProjector ? '📽️' : (f.type == DeviceType.phone ? '📱' : '📺'),
                              style: const TextStyle(fontSize: 28)),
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
                          const Pill('Подключить', color: Pal.green),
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

  Widget _history() {
    return ValueListenableBuilder<List<HistoryItem>>(
      valueListenable: Storage.instance.history,
      builder: (context, list, _) {
        if (list.isEmpty) return const SizedBox();
        String time(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle('🧾 Последние действия', action: 'Очистить', onAction: Storage.instance.clearHistory),
            Glass(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (final h in list.take(7))
                    ListTile(
                      dense: true,
                      leading: Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: const Color(0x22FFFFFF), borderRadius: BorderRadius.circular(12)),
                        child: Text(h.emoji, style: const TextStyle(fontSize: 18)),
                      ),
                      title: Text(h.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                      trailing: Text(time(h.time), style: const TextStyle(color: Pal.muted)),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _intro() {
    if (Storage.instance.introSeen) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Glass(
        tint: Pal.accent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('👋 Как пользоваться', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            const Text('1. Нажми «Подключить» — я сам найду технику рядом.\n'
                '2. Нажми на карточку устройства — откроется пульт.\n'
                '3. Вкладка «Приколы» — картинки, звуки и пуки на экран 😄'),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () {
                  Storage.instance.introSeen = true;
                  Haptics.select();
                  setState(() {});
                },
                child: const Text('Понятно'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final last = Storage.instance.lastDevice;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: () => NetScan.instance.scan(force: true),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_greeting, style: const TextStyle(color: Pal.muted, fontSize: 15)),
                      const Text('Мой пульт', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Pal.text)),
                    ],
                  ),
                ),
                Pressable(
                  onTap: () => widget.onGo(3),
                  child: const Glass(
                    radius: 18,
                    padding: EdgeInsets.all(12),
                    child: Icon(Icons.tune_rounded, color: Colors.white),
                  ),
                ),
              ],
            ),
            _intro(),
            const SizedBox(height: 18),
            _cardsCarousel(),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _action('➕', 'Подключить', () async {
                  await connectFlow(context);
                  if (mounted) setState(() {});
                }, colors: Pal.gWifi),
                _action('😂', 'Приколы', () => widget.onGo(2), colors: Pal.gFun),
                _action('💨', 'Пук!', _quickFart, colors: const [Color(0xFF78350F), Color(0xFFB45309)]),
                _action('📲', 'Принять', () {
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReceiverScreen()));
                }, colors: Pal.gPhone),
              ],
            ),
            if (last != null) ...[
              SectionTitle('⚡ Быстрый пульт • ${last.name}', action: 'Открыть', onAction: () => openDevice(context, last)),
              QuickRemote(key: ValueKey(last.id), device: last),
            ],
            _nearby(),
            _history(),
          ],
        ),
      ),
    );
  }
}

/// Быстрые кнопки для последнего устройства (подключается только при нажатии).
class QuickRemote extends StatefulWidget {
  const QuickRemote({super.key, required this.device});
  final Device device;

  @override
  State<QuickRemote> createState() => _QuickRemoteState();
}

class _QuickRemoteState extends State<QuickRemote> {
  RemoteDriver? _driver;
  final Random _rnd = Random();

  RemoteDriver get _d => _driver ??= createDriver(widget.device);

  @override
  void dispose() {
    _driver?.dispose();
    super.dispose();
  }

  Future<void> _key(RKey k, String label) async {
    final d = _d;
    try {
      if (!await d.ensureConnected()) {
        Haptics.error();
        final m = d.status.value.message;
        if (mounted) snack(context, m.isEmpty ? 'Не получилось подключиться. Открой полный пульт.' : m);
        return;
      }
      await d.send(k);
      Storage.instance.log('🎮', '$label • ${widget.device.name}');
    } catch (e) {
      Haptics.error();
      if (mounted) snack(context, netError(e));
    }
  }

  Future<void> _phone(String type, String label, [String id = '']) async {
    final d = _d;
    if (d is PhoneDriver && await d.prank(type, id)) {
      Storage.instance.log('😈', '$label → ${widget.device.name}');
    } else {
      Haptics.error();
      if (mounted) snack(context, 'Телефон друга не отвечает');
    }
  }

  @override
  Widget build(BuildContext context) {
    final dev = widget.device;
    List<Widget> keys;
    if (dev.type == DeviceType.phone) {
      keys = [
        KeyBtn(text: '💨', label: 'Пук', onTap: () => _phone('sound', 'Пук', fartFx[_rnd.nextInt(fartFx.length)].title)),
        KeyBtn(text: '📳', label: 'Вибро', onTap: () => _phone('vibrate', 'Вибро')),
        KeyBtn(text: '🔦', label: 'Фонарик', onTap: () => _phone('torch', 'Фонарик')),
        KeyBtn(icon: Icons.stop_rounded, label: 'Стоп', color: Pal.red, onTap: () => _phone('stop', 'Стоп')),
      ];
    } else if (dev.isProjector) {
      keys = [
        KeyBtn(icon: Icons.power_settings_new_rounded, label: 'Питание', color: Pal.red, onTap: () => _key(RKey.power, 'Питание')),
        KeyBtn(text: '❄️', label: 'Стоп-кадр', onTap: () => _key(RKey.freeze, 'Стоп-кадр')),
        KeyBtn(text: '⬛', label: 'Скрыть', onTap: () => _key(RKey.blank, 'Скрыть экран')),
        KeyBtn(icon: Icons.volume_up_rounded, label: 'Громче', onTap: () => _key(RKey.volUp, 'Громче')),
      ];
    } else {
      keys = [
        KeyBtn(icon: Icons.power_settings_new_rounded, label: 'Питание', color: Pal.red, onTap: () => _key(RKey.power, 'Питание')),
        KeyBtn(icon: Icons.volume_down_rounded, label: 'Тише', onTap: () => _key(RKey.volDown, 'Тише')),
        KeyBtn(icon: Icons.volume_up_rounded, label: 'Громче', onTap: () => _key(RKey.volUp, 'Громче')),
        KeyBtn(icon: Icons.volume_off_rounded, label: 'Без звука', onTap: () => _key(RKey.mute, 'Без звука')),
      ];
    }
    return Glass(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: keys),
    );
  }
}

// =================== Устройства ===================

class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key});

  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  @override
  void initState() {
    super.initState();
    Storage.instance.rev.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    Storage.instance.rev.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = Storage.instance.devices;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
        children: [
          const Text('Устройства', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('${list.length} подключено • нажми, чтобы открыть пульт', style: const TextStyle(color: Pal.muted)),
          const SizedBox(height: 16),
          WideBtn(
            text: 'Подключить устройство',
            emoji: '➕',
            color: Pal.accent,
            onTap: () async {
              await connectFlow(context);
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: 16),
          for (final d in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SizedBox(
                height: 150,
                child: DeviceCard(
                  device: d,
                  onTap: () async {
                    await openDevice(context, d);
                    if (mounted) setState(() {});
                  },
                  onMenu: () => deviceMenu(context, d, () {
                    if (mounted) setState(() {});
                  }),
                ),
              ),
            ),
          if (list.isEmpty)
            const Box(child: Text('Пока пусто. Нажми «Подключить устройство» — я сам найду технику рядом.')),
        ],
      ),
    );
  }
}

// =================== Ещё ===================

class MorePage extends StatefulWidget {
  const MorePage({super.key});

  @override
  State<MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<MorePage> {
  final Storage _s = Storage.instance;

  Widget _switch(String emoji, String title, String sub, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      value: value,
      onChanged: (v) {
        Haptics.select();
        onChanged(v);
        setState(() {});
      },
      secondary: Text(emoji, style: const TextStyle(fontSize: 24)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(sub, style: const TextStyle(color: Pal.muted, fontSize: 12.5)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
        children: [
          const Text('Ещё', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
          const SizedBox(height: 16),
          SizedBox(
            height: 92,
            child: BigTile(
              emoji: '📲',
              title: 'Принимать приколы',
              subtitle: 'Открой на телефоне друга — и присылай ему пуки, картинки, вибрацию',
              colors: Pal.gPhone,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReceiverScreen())),
            ),
          ),
          const SectionTitle('Настройки'),
          Glass(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _switch('📳', 'Вибро-отклик', 'Лёгкая вибрация при нажатиях', _s.haptics, (v) => _s.haptics = v),
                _switch('🔋', 'Экономия батареи', 'Меньше эффектов и кадров в анимациях', _s.saver, (v) => _s.saver = v),
              ],
            ),
          ),
          const SectionTitle('Помощь'),
          const Glass(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('📽️ Проектор Epson не находится?', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 6),
                Text('В меню проектора → «Сеть»: включи Wi-Fi/LAN и «Управление по сети». '
                    '«Режим ожидания» → «Связь вкл.». Телефон и проектор — в одной сети.',
                    style: TextStyle(color: Pal.muted)),
                SizedBox(height: 14),
                Text('🖼️ Как вывести прикол на проектор?', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 6),
                Text('Вкладка «Приколы» → «📱 Этот телефон» и включи трансляцию экрана '
                    '(Epson iProjection, «Трансляция» Xiaomi или HDMI-кабель).',
                    style: TextStyle(color: Pal.muted)),
                SizedBox(height: 14),
                Text('🔴 Нет Wi-Fi у техники?', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 6),
                Text('«Подключить» → «ИК-пульт»: телефон работает как обычный пульт.', style: TextStyle(color: Pal.muted)),
              ],
            ),
          ),
          const SectionTitle('Данные'),
          WideBtn(
            text: 'Очистить историю',
            emoji: '🧹',
            onTap: () {
              _s.clearHistory();
              snack(context, 'История очищена');
            },
          ),
          const SizedBox(height: 24),
          const Center(child: Text('Пульт 5.0 • сделано с ❤️', style: TextStyle(color: Pal.muted))),
        ],
      ),
    );
  }
}
