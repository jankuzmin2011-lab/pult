// Добавление телевизора/проектора по Wi-Fi.
import 'package:flutter/material.dart';

import '../models.dart';
import '../util/scanner.dart';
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
    final extra = <String, String>{};
    if (type == DeviceType.projector || type == DeviceType.epson) {
      final pwd = await askText(context, 'Пароль проектора (если есть)',
          'Нет пароля — нажми «Отмена»');
      if (pwd != null) extra['password'] = pwd;
    }
    if (!mounted) return;
    Navigator.pop(
      context,
      Device(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name, ip: ip, type: type, extra: extra),
    );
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
      appBar: AppBar(title: const Text('📡 Поиск в Wi-Fi')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          const Text('Телефон и техника должны быть в одной Wi-Fi сети.',
              style: TextStyle(color: Pal.muted)),
          const SizedBox(height: 12),
          ValueListenableBuilder<double?>(
            valueListenable: _net.progress,
            builder: (context, p, _) {
              if (p == null) return const SizedBox();
              return Box(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Ищу… ${(p * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(value: p, minHeight: 8),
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
                      '• У Epson включи в меню: Сеть → Управление по сети (и «Режим ожидания: Связь вкл.»).\n'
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
          const SectionTitle('Добавить вручную по IP'),
          const Text('IP есть в настройках телевизора/проектора: Сеть → Состояние сети.',
              style: TextStyle(color: Pal.muted, fontSize: 13)),
          const SizedBox(height: 10),
          TextField(
            controller: _ipCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'IP-адрес', hintText: '192.168.1.25'),
          ),
          const SizedBox(height: 12),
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
