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
  bool _scanning = false;
  double _progress = 0;
  String? _error;
  final List<FoundDevice> _found = <FoundDevice>[];
  final _ipCtrl = TextEditingController();
  DeviceType _type = DeviceType.androidTv;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    _ipCtrl.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    if (_scanning) return;
    setState(() {
      _scanning = true;
      _progress = 0;
      _error = null;
      _found.clear();
    });
    try {
      await scanNetwork(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
        onFound: (d) {
          if (mounted) setState(() => _found.add(d));
        },
      );
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _scanning = false);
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
          if (_scanning)
            Box(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Ищу… ${(_progress * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(value: _progress, minHeight: 8),
                  ),
                ],
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(_error!, style: const TextStyle(color: Pal.red)),
            ),
          for (final f in _found)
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
                          Text('${f.type.title} • ${f.ip}', style: const TextStyle(color: Pal.muted, fontSize: 12.5)),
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
          if (!_scanning && _found.isEmpty && _error == null)
            const Box(
              child: Text(
                'Ничего не нашлось 🤔\n'
                '• Включи телевизор или проектор.\n'
                '• Проверь, что телефон в той же Wi-Fi сети.\n'
                '• Нет Wi-Fi у техники? Используй ИК-пульт или Bluetooth на главном экране.',
              ),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _scanning ? null : _scan,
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
