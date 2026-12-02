// Добавление телевизора/проектора по Wi-Fi.
import 'package:flutter/material.dart';

import '../models.dart';
import '../util/scanner.dart';
import 'bt_setup_screen.dart';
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
              child: Text('Что это за устройство?\n${h.label} • ${h.ip}',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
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

  Widget _way(String emoji, String title, String sub, List<Color> colors, VoidCallback onTap) {
    return SizedBox(
      height: 78,
      child: BigTile(emoji: emoji, title: title, subtitle: sub, colors: colors, onTap: onTap),
    );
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Подключить')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          const Text('Ищу телевизоры, проекторы и телефоны рядом. Нажми на найденное — и готово.',
              style: TextStyle(color: Pal.muted)),
          ValueListenableBuilder<String>(
            valueListenable: _net.summary,
            builder: (context, sum, _) => sum.isEmpty
                ? const SizedBox()
                : Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(sum, style: const TextStyle(color: Pal.muted, fontSize: 12)),
                  ),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<double?>(
            valueListenable: _net.progress,
            builder: (context, p, _) {
              if (p == null) return const SizedBox();
              return Glass(
                child: Row(
                  children: [
                    const SizedBox(width: 64, height: 64, child: Radar()),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Ищу рядом… ${(p * 100).round()}%',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(value: p, minHeight: 7),
                          ),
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
                : Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(e, style: const TextStyle(color: Pal.red)),
                  ),
          ),
          ValueListenableBuilder<List<FoundDevice>>(
            valueListenable: _net.found,
            builder: (context, found, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final f in found)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Box(
                      onTap: () => _finish(f.ip, f.type, f.name),
                      child: Row(
                        children: [
                          Text(f.type.isWifiProjector ? '📽️' : '📺', style: const TextStyle(fontSize: 32)),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(f.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                Text('${f.type.title} • ${f.ip}',
                                    style: const TextStyle(color: Pal.muted, fontSize: 12.5)),
                              ],
                            ),
                          ),
                          _added(f.ip)
                              ? const Text('уже есть', style: TextStyle(color: Pal.muted))
                              : const Icon(Icons.add_circle, color: Pal.green, size: 30),
                        ],
                      ),
                    ),
                  ),
                if (found.isEmpty && !_net.scanning)
                  const Box(
                    child: Text(
                      'Ничего не нашлось 🤔\n'
                      '• Включи телевизор или проектор.\n'
                      '• Проверь, что телефон в той же Wi-Fi сети.\n'
                      '• Epson: в меню проектора «Сеть» включи управление по сети, а «Режим ожидания» — «Связь вкл.».\n'
                      '• Если в роутере включена «изоляция клиентов» или это гостевая сеть — устройства не видят друг друга.\n'
                      '• Нет Wi-Fi у техники? Используй ИК-пульт или Bluetooth на главном экране.',
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _scan,
            icon: const Icon(Icons.refresh),
            label: const Text('Искать снова'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
          ValueListenableBuilder<List<NetHost>>(
            valueListenable: _net.hosts,
            builder: (context, hosts, _) {
              final known = _net.found.value.map((f) => f.ip).toSet();
              final others = hosts.where((h) => !known.contains(h.ip)).toList();
              if (others.isEmpty) return const SizedBox();
              return Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text('🔎 Другие устройства в сети (${others.length})',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: const Text('Не узнал сам? Нажми и выбери, что это', style: TextStyle(fontSize: 12)),
                  children: [
                    for (final h in others)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.devices_other),
                        title: Text(h.label),
                        subtitle: Text('${h.ip} • порты: ${h.ports.join(', ')}', style: const TextStyle(fontSize: 11.5)),
                        onTap: () => _pickType(h),
                      ),
                  ],
                ),
              );
            },
          ),
          const SectionTitle('Другие способы'),
          _way('🔴', 'ИК-пульт', 'Как обычный пульт, без Wi-Fi', Pal.gIr, () => _push(const IrSetupScreen())),
          const SizedBox(height: 10),
          _way('🔵', 'Bluetooth', 'Пульт и клавиатура для ТВ и телефонов', Pal.gBt, () => _push(const BtSetupScreen())),
          const SizedBox(height: 10),
          _way('📱', 'Телефон друга', 'Друг нажимает «Принять» в Пульте — и он появится выше', Pal.gPhone, () {
            snack(context, 'На телефоне друга: Пульт → «📲 Принять». Потом нажми «Искать снова».');
          }),
          const SectionTitle('Добавить вручную по IP'),
          const Text('IP есть в настройках телевизора/проектора: Сеть → Состояние сети.',
              style: TextStyle(color: Pal.muted, fontSize: 13)),
          const SizedBox(height: 10),
          TextField(
            controller: _ipCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'IP-адрес', hintText: '192.168.1.25'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _autoDetect,
            icon: const Icon(Icons.auto_fix_high),
            label: const Text('Определить автоматически'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          ),
          const SizedBox(height: 12),
          const Text('Или выбери тип сам:', style: TextStyle(color: Pal.muted)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in DeviceTypeText.wifiTypes)
                ChoiceChip(
                  label: Text(t.title),
                  selected: _type == t,
                  onSelected: (_) => setState(() => _type = t),
                ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _manual,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: const Text('Добавить'),
          ),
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
          ..color = Color.fromARGB(((1 - p) * 200).round(), 139, 92, 246)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    canvas.drawCircle(center, 7, Paint()..color = const Color(0xFFC4B5FD));
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => old.t != t;
}
