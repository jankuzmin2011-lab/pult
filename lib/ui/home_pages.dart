// Главная (как в банке: карточки устройств, быстрые действия, история),
// «Устройства» и «Ещё».
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../drivers/driver.dart';
import '../drivers/ir_driver.dart';
import '../drivers/phone_driver.dart';
import '../models.dart';
import '../phone/receiver_screen.dart';
import '../screen/sounds.dart';
import '../util/scanner.dart';
import 'add_wifi_screen.dart';
import 'drivers_factory.dart';
import 'epson_screen.dart';
import 'kit.dart';
import 'remote_screen.dart';

/// Открыть пульт устройства.
Future<void> openDevice(BuildContext context, Device d, {int tab = 0}) async {
  Storage.instance.lastDeviceId = d.id;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RemoteScreen(device: d, initialTab: tab)));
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

Future<void> deviceMenu(BuildContext context, Device d) async {
  final action = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Pal.sheet,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(width: 36, height: 5, decoration: BoxDecoration(color: Pal.surface3, borderRadius: BorderRadius.circular(3))),
            ),
            const SizedBox(height: 14),
            Text(d.name, textAlign: TextAlign.center, style: T.headline),
            Text('${d.type.title} · ${d.via}', textAlign: TextAlign.center, style: T.sub),
            const SizedBox(height: 14),
            Group(children: [
              Cell(icon: Icons.open_in_new_rounded, title: 'Открыть пульт', onTap: () => Navigator.pop(c, 'open')),
              Cell(icon: Icons.edit_rounded, color: Pal.orange, title: 'Переименовать', onTap: () => Navigator.pop(c, 'rename')),
              Cell(icon: Icons.delete_outline_rounded, color: Pal.red, title: 'Удалить', onTap: () => Navigator.pop(c, 'delete')),
            ]),
          ],
        ),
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
    DriverPool.drop(d);
    await Storage.instance.remove(d);
    Haptics.medium();
  }
}

/// Значок устройства в цветном круге.
Widget deviceBadge(Device d, {double size = 42}) => IconBadge(
      color: deviceTint(d),
      size: size,
      child: DeviceIcon(device: d, size: size * 0.5, color: Color.lerp(deviceTint(d), Colors.white, 0.25)!),
    );

/// Слушает изменения списка устройств.
mixin _DevicesListener<W extends StatefulWidget> on State<W> {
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
}

// =================== Главная ===================

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.onGo});
  final ValueChanged<int> onGo;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with _DevicesListener<HomePage> {
  final AudioPlayer _audio = AudioPlayer();
  final Random _rnd = Random();
  final PageController _cards = PageController(viewportFraction: 0.92);
  int _page = 0;

  List<Device> get _devices {
    final list = [...Storage.instance.devices];
    final last = Storage.instance.lastDeviceId;
    list.sort((a, b) => (a.id == last ? 0 : 1).compareTo(b.id == last ? 0 : 1));
    return list;
  }

  @override
  void initState() {
    super.initState();
    NetScan.instance.scan();
  }

  @override
  void dispose() {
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
    if (mounted) await openDevice(context, d);
  }

  Widget _shortcut(IconData icon, String label, Color color, VoidCallback onTap) {
    return Expanded(
      child: Pressable(
        onTap: onTap,
        scale: 0.9,
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(color: Pal.surface, shape: BoxShape.circle, border: Border.all(color: Pal.line, width: 0.7)),
              child: Icon(icon, color: color, size: 25),
            ),
            const SizedBox(height: 7),
            Text(label, style: TextStyle(fontSize: 12.5, color: Pal.text, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Widget _cardsCarousel() {
    final list = _devices;
    if (list.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: _EmptyHero(onConnect: () => connectFlow(context)),
      );
    }
    return Column(
      children: [
        SizedBox(
          height: 236,
          child: PageView.builder(
            controller: _cards,
            itemCount: list.length,
            onPageChanged: (i) {
              Haptics.select();
              setState(() => _page = i);
            },
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: HeroCard(
                key: ValueKey(list[i].id),
                device: list[i],
                onOpen: () => openDevice(context, list[i]),
                onMenu: () => deviceMenu(context, list[i]),
              ),
            ),
          ),
        ),
        if (list.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < list.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _page ? Pal.text : Pal.faint,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _nearby() {
    final net = NetScan.instance;
    return ValueListenableBuilder<List<FoundDevice>>(
      valueListenable: net.found,
      builder: (context, found, _) {
        final fresh = found.where((f) => !Storage.instance.devices.any((d) => d.ip == f.ip)).toList();
        return ValueListenableBuilder<double?>(
          valueListenable: net.progress,
          builder: (context, p, _) {
            if (fresh.isEmpty && p == null) return const SizedBox();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle('Рядом', action: p == null ? 'Обновить' : null, onAction: () => net.scan(force: true)),
                Group(children: [
                  if (p != null)
                    Cell(
                      leading: const SizedBox(
                        width: 42,
                        height: 42,
                        child: Padding(padding: EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2.2)),
                      ),
                      title: 'Ищу технику рядом…',
                      subtitle: '${(p * 100).round()}%',
                      chevron: false,
                    ),
                  for (final f in fresh)
                    Cell(
                      leading: deviceBadge(Device(id: '', name: f.name, ip: f.ip, type: f.type)),
                      title: f.name,
                      subtitle: '${f.type.title} · ${f.ip}',
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(color: Pal.brand, borderRadius: BorderRadius.circular(20)),
                        child: Text('Добавить', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Pal.on(Pal.brand))),
                      ),
                      onTap: () => _quickAdd(f),
                    ),
                ]),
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
        String time(DateTime t) {
          final now = DateTime.now();
          final hm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
          if (now.year == t.year && now.month == t.month && now.day == t.day) return hm;
          return '${t.day.toString().padLeft(2, '0')}.${t.month.toString().padLeft(2, '0')}';
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle('История', action: 'Очистить', onAction: Storage.instance.clearHistory),
            Group(children: [
              for (final h in list.take(6))
                Cell(
                  emoji: h.emoji,
                  color: Pal.accentLight,
                  title: cleanTitle(h.text),
                  trailing: Text(time(h.time), style: T.caption),
                  chevron: false,
                ),
            ]),
          ],
        );
      },
    );
  }

  Widget _intro() {
    if (Storage.instance.introSeen) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Glass(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBadge(icon: Icons.lightbulb_rounded, color: Pal.yellow, size: 36),
                SizedBox(width: 12),
                Expanded(child: Text('Как пользоваться', style: T.headline)),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '1. «Подключить» — Пульт сам найдёт технику рядом.\n'
              '2. Нажмите на карточку — откроется пульт. Кнопки на карточке работают сразу.\n'
              '3. Вкладка «Приколы» — картинки, звуки и анимации на экран.',
              style: TextStyle(color: Pal.muted, height: 1.5),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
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
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: () => NetScan.instance.scan(force: true),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(0, 6, 0, 120),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LargeHeader(
                subtitle: _greeting,
                title: 'Пульт',
                actions: [GlassIconButton(icon: Icons.add_rounded, onTap: () => connectFlow(context))],
              ),
            ),
            const SizedBox(height: 14),
            _cardsCarousel(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
              child: Row(
                children: [
                  _shortcut(Icons.add_link_rounded, 'Подключить', Pal.accentLight, () => connectFlow(context)),
                  _shortcut(Icons.celebration_rounded, 'Приколы', Pal.pink, () => widget.onGo(2)),
                  _shortcut(Icons.air_rounded, 'Пук', Pal.orange, _quickFart),
                  _shortcut(Icons.phonelink_ring_rounded, 'Принять', Pal.green, () {
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReceiverScreen()));
                  }),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [_nearby(), _history()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHero extends StatelessWidget {
  const _EmptyHero({required this.onConnect});
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          colors: [Color(0xFF0B3A7A), Color(0xFF0A1A33), Color(0xFF0B0C10)],
          stops: [0, 0.6, 1],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: const Color(0x22FFFFFF), width: 0.7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.settings_remote_rounded, color: Colors.white, size: 30),
          const Spacer(),
          const Text('Добавьте устройство',
              style: TextStyle(fontFamily: 'InterDisplay', fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: -0.5)),
          const SizedBox(height: 4),
          const SizedBox(height: 14),
          Pressable(
            onTap: onConnect,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
              child: const Text('Подключить', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w600, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Карточка устройства как банковская карта, со стеклянными кнопками.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.device, required this.onOpen, required this.onMenu});
  final Device device;
  final VoidCallback onOpen;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final d = device;
    final tint = deviceTint(d);
    return Pressable(
      onTap: onOpen,
      onLongPress: onMenu,
      scale: 0.985,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(
            colors: [Color.lerp(tint, Colors.black, 0.25)!, Color.lerp(tint, Colors.black, 0.72)!, const Color(0xFF0B0C10)],
            stops: const [0, 0.55, 1],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: const Color(0x26FFFFFF), width: 0.7),
        ),
        child: Stack(
          children: [
            Positioned(right: -22, top: -6, child: DeviceIcon(device: d, size: 170, color: const Color(0x24FFFFFF))),
            Positioned(
              left: -70,
              top: -90,
              child: Container(
                width: 240,
                height: 240,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [Color(0x30FFFFFF), Color(0x00FFFFFF)]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      DeviceIcon(device: d, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(d.type == DeviceType.ir ? 'ИК-пульт' : '${d.type.title} · ${d.via}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13, fontWeight: FontWeight.w500)),
                      ),
                      GestureDetector(
                        onTap: onMenu,
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.more_horiz_rounded, color: Color(0xCCFFFFFF)),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(d.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontFamily: 'InterDisplay', fontSize: 26, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: -0.6)),
                  const SizedBox(height: 2),
                  Text(d.ip.isEmpty ? 'Без Wi-Fi' : d.ip, style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 13)),
                  const SizedBox(height: 12),
                  QuickActions(device: d, onOpen: onOpen),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Стеклянные кнопки на карточке. Подключаются только при нажатии.
class QuickActions extends StatefulWidget {
  const QuickActions({super.key, required this.device, required this.onOpen});
  final Device device;
  final VoidCallback onOpen;

  @override
  State<QuickActions> createState() => _QuickActionsState();
}

class _QuickActionsState extends State<QuickActions> {
  RemoteDriver? _driver;
  final Random _rnd = Random();

  RemoteDriver get _d => _driver ??= DriverPool.acquire(widget.device);

  @override
  void dispose() {
    if (_driver != null) DriverPool.release(widget.device);
    super.dispose();
  }

  Future<void> _key(RKey k, String label) async {
    final d = _d;
    try {
      if (!await d.ensureConnected()) {
        if (widget.device.type != DeviceType.ir && await IrFallback.send(widget.device, k)) {
          if (mounted) snack(context, 'Отправлено по ИК');
          return;
        }
        Haptics.error();
        final m = d.status.value.message;
        if (mounted) snack(context, m.isEmpty ? 'Не получилось подключиться. Откройте пульт.' : cleanTitle(m));
        return;
      }
      await d.send(k);
      Storage.instance.log('🎮', '$label · ${widget.device.name}');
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

  Widget _btn(IconData icon, String label, VoidCallback onTap, {Color? tint}) {
    return Pressable(
      onTap: onTap,
      scale: 0.88,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassShape(
            oval: true,
            width: 48,
            height: 48,
            tint: tint,
            dark: true,
            child: Center(child: Icon(icon, color: Colors.white, size: 22)),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xCCFFFFFF), fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dev = widget.device;
    List<Widget> keys;
    if (dev.type == DeviceType.phone) {
      keys = [
        _btn(Icons.air_rounded, 'Пук', () => _phone('sound', 'Пук', fartFx[_rnd.nextInt(fartFx.length)].title)),
        _btn(Icons.vibration_rounded, 'Вибро', () => _phone('vibrate', 'Вибро')),
        _btn(Icons.flashlight_on_rounded, 'Фонарик', () => _phone('torch', 'Фонарик')),
        _btn(Icons.stop_rounded, 'Стоп', () => _phone('stop', 'Стоп')),
      ];
    } else if (dev.isProjector) {
      keys = [
        _btn(Icons.power_settings_new_rounded, 'Питание', () => _key(RKey.power, 'Питание'), tint: const Color(0x99FF453A)),
        _btn(Icons.ac_unit_rounded, 'Стоп-кадр', () => _key(RKey.freeze, 'Стоп-кадр')),
        _btn(Icons.visibility_off_rounded, 'Скрыть', () => _key(RKey.blank, 'Скрыть экран')),
        _btn(Icons.gamepad_rounded, 'Пульт', widget.onOpen),
      ];
    } else {
      keys = [
        _btn(Icons.power_settings_new_rounded, 'Питание', () => _key(RKey.power, 'Питание'), tint: const Color(0x99FF453A)),
        _btn(Icons.volume_down_rounded, 'Тише', () => _key(RKey.volDown, 'Тише')),
        _btn(Icons.volume_up_rounded, 'Громче', () => _key(RKey.volUp, 'Громче')),
        _btn(Icons.gamepad_rounded, 'Пульт', widget.onOpen),
      ];
    }
    return GlassLayer(
      dark: true,
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: keys),
    );
  }
}

// =================== Устройства ===================

class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key});

  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> with _DevicesListener<DevicesPage> {
  @override
  Widget build(BuildContext context) {
    final list = Storage.instance.devices;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),
        children: [
          LargeHeader(
            title: 'Устройства',
            subtitle: list.isEmpty ? 'Пока пусто' : '${list.length} ${_plural(list.length)}',
            actions: [GlassIconButton(icon: Icons.add_rounded, onTap: () => connectFlow(context))],
          ),
          const SizedBox(height: 14),
          if (list.isEmpty)
            const SizedBox()
          else
            Group(children: [
              for (final d in list)
                Cell(
                  leading: deviceBadge(d),
                  title: d.name,
                  subtitle: [d.type.title, d.via, if (d.ip.isNotEmpty) d.ip].join(' · '),
                  onTap: () => openDevice(context, d),
                  onLongPress: () => deviceMenu(context, d),
                  trailing: GestureDetector(
                    onTap: () => deviceMenu(context, d),
                    child: Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(Icons.more_horiz_rounded, color: Pal.muted),
                    ),
                  ),
                ),
            ]),
          const SizedBox(height: 16),
          WideBtn(text: 'Подключить устройство', icon: Icons.add_rounded, color: Pal.brand, onTap: () => connectFlow(context)),
          const SizedBox(height: 10),
          WideBtn(
            text: 'Проектор Epson: настройка',
            icon: Icons.videocam_rounded,
            onTap: () async {
              final d = await Navigator.of(context).push<Device>(MaterialPageRoute(builder: (_) => const EpsonSetupScreen()));
              if (d == null || !context.mounted) return;
              await Storage.instance.add(d);
              Storage.instance.log('➕', 'Добавлено: ${d.name}');
              if (context.mounted) await openDevice(context, d);
            },
          ),
        ],
      ),
    );
  }

  String _plural(int n) {
    final m10 = n % 10;
    final m100 = n % 100;
    if (m10 == 1 && m100 != 11) return 'устройство';
    if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return 'устройства';
    return 'устройств';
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

  Widget _switch(IconData icon, Color color, String title, String? sub, bool value, ValueChanged<bool> onChanged) {
    return Cell(
      icon: icon,
      color: color,
      title: title,
      subtitle: sub,
      chevron: false,
      trailing: Switch(
        value: value,
        activeTrackColor: Pal.green,
        onChanged: (v) {
          Haptics.select();
          onChanged(v);
          setState(() {});
        },
      ),
    );
  }

  void _restyle() {
    GlassConfig.version.value++;
  }

  Widget _segment(List<String> labels, int index, ValueChanged<int> onChanged) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: GlassLayer(child: GlassSegmented(labels: labels, index: index, onChanged: onChanged)),
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
        child: Text(t, style: T.caption),
      );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),
        children: [
          LargeHeader(title: 'Ещё'),
          const SectionTitle('Оформление'),
          Container(
            decoration: BoxDecoration(color: Pal.surface, borderRadius: BorderRadius.circular(22)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _label('СТИЛЬ'),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: StylePicker(
                    value: _s.style,
                    onChanged: (i) {
                      _s.style = i;
                      Haptics.select();
                      if (i == kUltraStyle) NavState.tab = 3; // сразу в секретную вкладку
                      setState(() {});
                      ThemeCtl.apply();
                    },
                  ),
                ),
                if (_s.style <= 1) ...[
                  _label('ТЕМА'),
                  _segment(const ['Авто', 'Светлая', 'Тёмная'], _s.themeMode.clamp(0, 2).toInt(), (i) {
                    _s.themeMode = i;
                    setState(() {});
                    ThemeCtl.apply();
                  }),
                ],
                _label('СТЕКЛО'),
                _segment(const ['Живое', 'Простое', 'Выкл.'], _s.glassMode.clamp(0, 2).toInt(), (i) {
                  _s.glassMode = i;
                  setState(() {});
                  _restyle();
                }),
              ],
            ),
          ),
          const SectionTitle('Отклик и батарея'),
          Group(children: [
            _switch(Icons.vibration_rounded, Pal.purple, 'Вибрация', null, _s.haptics, (v) => _s.haptics = v),
            _switch(Icons.battery_saver_rounded, Pal.yellow, 'Экономия батареи', null, _s.saver, (v) {
              _s.saver = v;
              _restyle();
            }),
          ]),
          const SectionTitle('Режимы'),
          Group(children: [
            Cell(
              icon: Icons.phonelink_ring_rounded,
              color: Pal.green,
              title: 'Принимать приколы',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReceiverScreen())),
            ),
          ]),
          const SectionTitle('Данные'),
          Group(children: [
            Cell(
              icon: Icons.delete_sweep_rounded,
              color: Pal.red,
              title: 'Очистить историю',
              chevron: false,
              onTap: () {
                _s.clearHistory();
                snack(context, 'История очищена');
              },
            ),
          ]),
          const SizedBox(height: 30),
          Center(
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.asset('assets/mascot.png', width: 64, height: 64),
                ),
                const SizedBox(height: 8),
                Text('Пульт 12.0', style: T.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
