// Добавление телевизора/проектора по Wi-Fi.
import 'package:flutter/material.dart';

import '../models.dart';
import '../util/scanner.dart';
import 'bt_setup_screen.dart';
import 'epson_screen.dart';
import 'ir_setup_screen.dart';
import 'kit.dart';

class AddWifiScreen extends StatefulWidget {
  const AddWifiScreen({super.key});

  @override
  State<AddWifiScreen> createState() => _AddWifiScreenState();
}

class _AddWifiScreenState extends State<AddWifiScreen> {
  final _ipCtrl = TextEditingController();
  DeviceType _type = DeviceType.androidTv;
  final NetScan _net = NetScan.instance;

  @override
  void initState() {
    super.initState();
    _net.scan();
  }

  @override
  void dispose() {
    _ipCtrl.dispose();
    super.dispose();
  }

  void _scan() {
    _net.scan(force: true);
  }

  bool _added(String ip) => Storage.instance.devices.any((d) => d.ip == ip);

  Future<void> _finish(String ip, DeviceType type, String name) async {
    if (!mounted) return;
    Navigator.pop(
      context,
      Device(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name, ip: ip, type: type),
    );
  }

  Future<void> _pickType(NetHost h) async {
    final t = await showModalBottomSheet<DeviceType>(
      context: context,
      backgroundColor: Pal.sheet,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Что это за устройство?\n${h.label} · ${h.ip}', style: T.headline),
            ),
            for (final t in DeviceTypeText.wifiTypes)
              ListTile(title: Text(t.title), onTap: () => Navigator.pop(c, t)),
          ],
        ),
      ),
    );
    if (t != null) await _finish(h.ip, t, h.name ?? h.label);
  }

  Future<void> _push(Widget screen) async {
    final d = await Navigator.of(context).push<Device>(MaterialPageRoute(builder: (_) => screen));
    if (d != null && mounted) Navigator.pop(context, d);
  }

  Future<void> _autoDetect() async {
    final ip = _ipCtrl.text.trim();
    if (!RegExp(r'^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$').hasMatch(ip)) {
      snack(context, 'Адрес должен быть таким: 192.168.1.25');
      return;
    }
    snack(context, 'Проверяю $ip…');
    final d = await probeOne(ip);
    if (!mounted) return;
    if (d == null) {
      snack(context, 'Не узнал устройство. Выбери тип ниже и нажми «Добавить».');
      return;
    }
    await _finish(d.ip, d.type, d.name);
  }

  void _manual() {
    final ip = _ipCtrl.text.trim();
    if (!RegExp(r'^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$').hasMatch(ip)) {
      snack(context, 'Адрес должен быть таким: 192.168.1.25');
      return;
    }
    final isPj = _type.isWifiProjector;
    _finish(ip, _type, '${isPj ? 'Проектор' : 'Телевизор'} (.${ip.split('.').last})');
  }

  Device _temp(FoundDevice f) => Device(id: '', name: f.name, ip: f.ip, type: f.type);

  Widget _foundCell(FoundDevice f) {
    final d = _temp(f);
    final added = _added(f.ip);
    return Cell(
      leading: IconBadge(color: deviceTint(d), child: DeviceIcon(device: d, size: 21, color: deviceTint(d))),
      title: f.name,
      subtitle: '${f.type.title} · ${f.ip}',
      trailing: added
          ? const Text('уже есть', style: T.caption)
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(color: Pal.accent, borderRadius: BorderRadius.circular(20)),
              child: const Text('Добавить', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Colors.white)),
            ),
      onTap: () => _finish(f.ip, f.type, f.name),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Подключение', style: T.headline), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          ValueListenableBuilder<double?>(
            valueListenable: _net.progress,
            builder: (context, p, _) {
              final busy = p != null;
              return Glass(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                child: Row(
                  children: [
                    SizedBox(
                      width: 56,
                      height: 56,
                      child: busy ? const Radar() : const Icon(Icons.wifi_find_rounded, color: Pal.accentLight, size: 30),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p != null ? 'Ищу рядом… ${(p * 100).round()}%' : 'Поиск в Wi-Fi', style: T.headline),
                          const SizedBox(height: 3),
                          const Text('Телевизоры, проекторы и телефоны в вашей сети. Нажмите на найденное — и готово.',
                              style: T.sub),
                          if (busy) ...[
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(value: p, minHeight: 4, backgroundColor: Pal.surface3),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          ValueListenableBuilder<String?>(
            valueListenable: _net.error,
            builder: (context, e, _) => e == null
                ? const SizedBox()
                : Padding(padding: const EdgeInsets.only(top: 10), child: Text(e, style: const TextStyle(color: Pal.red))),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 74,
            child: BigTile(
              emoji: '📽️',
              title: 'Проектор Epson',
              subtitle: 'Пошаговое подключение и проверка',
              colors: Pal.gWifi,
              onTap: () => _push(const EpsonSetupScreen()),
            ),
          ),
          ValueListenableBuilder<List<FoundDevice>>(
            valueListenable: _net.found,
            builder: (context, found, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('Найдено'),
                if (found.isNotEmpty)
                  Group(children: [for (final f in found) _foundCell(f)])
                else if (!_net.scanning)
                  const Glass(
                    child: Text(
                      'Пока ничего не нашлось.\n'
                      '• Включите телевизор или проектор.\n'
                      '• Телефон должен быть в той же сети Wi-Fi.\n'
                      '• Гостевая сеть или «изоляция клиентов» в роутере мешают поиску.\n'
                      '• Нет Wi-Fi у техники? Используйте ИК-пульт ниже.',
                      style: TextStyle(color: Pal.muted, height: 1.45),
                    ),
                  )
                else
                  const Glass(child: Text('Ищу…', style: T.sub)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          WideBtn(text: 'Искать снова', icon: Icons.refresh_rounded, onTap: _scan),
          ValueListenableBuilder<List<NetHost>>(
            valueListenable: _net.hosts,
            builder: (context, hosts, _) {
              final known = _net.found.value.map((f) => f.ip).toSet();
              final others = hosts.where((h) => !known.contains(h.ip)).toList();
              if (others.isEmpty) return const SizedBox();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionTitle('Другие устройства в сети (${others.length})'),
                  Group(children: [
                    for (final h in others)
                      Cell(
                        icon: Icons.devices_other_rounded,
                        color: Pal.muted,
                        title: h.label,
                        subtitle: '${h.ip} · порты ${h.ports.join(', ')}',
                        onTap: () => _pickType(h),
                      ),
                  ]),
                ],
              );
            },
          ),
          const SectionTitle('Другие способы'),
          Group(children: [
            Cell(
              icon: Icons.settings_remote_rounded,
              color: Pal.red,
              title: 'ИК-пульт',
              subtitle: 'Телефон работает как обычный пульт, без Wi-Fi',
              onTap: () => _push(const IrSetupScreen()),
            ),
            Cell(
              icon: Icons.bluetooth_rounded,
              color: Pal.cyan,
              title: 'Bluetooth',
              subtitle: 'Пульт и клавиатура для ТВ и телефонов',
              onTap: () => _push(const BtSetupScreen()),
            ),
            Cell(
              icon: Icons.phonelink_ring_rounded,
              color: Pal.green,
              title: 'Телефон друга',
              subtitle: 'Друг открывает Пульт → «Принять». Он появится в «Найдено»',
              onTap: () => snack(context, 'На телефоне друга: Пульт → «Принять». Потом «Искать снова».'),
            ),
          ]),
          const SectionTitle('По IP-адресу'),
          const Text('IP есть в настройках техники: «Сеть» → «Состояние сети».', style: T.sub),
          const SizedBox(height: 10),
          TextField(
            controller: _ipCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: fieldDecoration('192.168.1.25'),
          ),
          const SizedBox(height: 10),
          WideBtn(text: 'Определить автоматически', icon: Icons.auto_fix_high_rounded, onTap: _autoDetect),
          const SizedBox(height: 14),
          const Text('Или выберите тип сами:', style: T.sub),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in DeviceTypeText.wifiTypes)
                ChoiceChip(
                  label: Text(t.title),
                  selected: _type == t,
                  showCheckmark: false,
                  onSelected: (_) {
                    Haptics.select();
                    setState(() => _type = t);
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),
          WideBtn(text: 'Добавить', color: Pal.accent, onTap: _manual),
        ],
      ),
    );
  }
}

/// Анимация «радар» — крутится только пока идёт поиск.
class Radar extends StatefulWidget {
  const Radar({super.key});

  @override
  State<Radar> createState() => _RadarState();
}

class _RadarState extends State<Radar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => CustomPaint(painter: _RadarPainter(_c.value)),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxR = size.shortestSide / 2;
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1.0;
      canvas.drawCircle(
        center,
        maxR * p,
        Paint()
          ..color = Color.fromARGB(((1 - p) * 210).round(), 10, 132, 255)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    canvas.drawCircle(center, 6, Paint()..color = const Color(0xFF5EADFF));
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => old.t != t;
}
