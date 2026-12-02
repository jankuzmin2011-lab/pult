// Настройка Bluetooth-пульта.
import 'package:flutter/material.dart';

import '../bt/bt_hid.dart';
import '../models.dart';
import 'kit.dart';

class BtSetupScreen extends StatefulWidget {
  const BtSetupScreen({super.key});

  @override
  State<BtSetupScreen> createState() => _BtSetupScreenState();
}

class _BtSetupScreenState extends State<BtSetupScreen> {
  bool _busy = false;
  String _msg = '';
  List<BtDeviceInfo> _devices = const [];

  @override
  void initState() {
    super.initState();
    // Сразу начинаем искать
    WidgetsBinding.instance.addPostFrameCallback((_) => _search());
  }

  void _say(String m) {
    if (mounted) setState(() => _msg = m);
  }

  Future<void> _search() async {
    setState(() {
      _busy = true;
      _msg = 'Проверяю Bluetooth…';
    });
    try {
      if (!await BtHid.supported()) {
        _say('Этот телефон не умеет работать Bluetooth-пультом (нужен Android 9+).');
        return;
      }
      if (!await BtHid.hasPermissions()) {
        await BtHid.requestPermissions();
        for (var i = 0; i < 30 && !await BtHid.hasPermissions(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
        if (!await BtHid.hasPermissions()) {
          _say('Нужно разрешение «Устройства поблизости». Нажми «Искать» ещё раз и разреши.');
          return;
        }
      }
      if (!await BtHid.enabled()) {
        _say('Включи Bluetooth на телефоне и нажми «Искать».');
        return;
      }
      await BtHid.start();
      _say('Ищу устройства рядом (около 10 секунд)…');
      await BtHid.scan();
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        final list = await BtHid.devices();
        if (mounted) setState(() => _devices = list);
      }
      _say(_devices.isEmpty ? 'Ничего не нашлось. Включи Bluetooth на телевизоре.' : '');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _pick(BtDeviceInfo d) {
    Navigator.pop(
      context,
      Device(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: d.name,
        ip: '',
        type: DeviceType.bt,
        extra: {'btAddress': d.address},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bluetooth-пульт', style: T.headline), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          const Box(
            child: Text(
              'Телефон станет Bluetooth-пультом и клавиатурой. Работает с Android TV, Xiaomi, '
              'Google TV, многими Samsung и LG, приставками.\n\n'
              '1. На телевизоре включи Bluetooth (Настройки → Пульты и аксессуары).\n'
              '2. Нажми «Искать» и выбери телевизор.\n'
              '3. Подтверди сопряжение на телевизоре.\n\n'
              '📱 Можно подключиться и к телефону друга (Android или iPhone): '
              'громкость, пауза/музыка, печать текста. Друг должен нажать «Подключить» у себя.',
            ),
          ),
          const SizedBox(height: 12),
          pair(
            WideBtn(text: _busy ? 'Ищу…' : 'Искать', emoji: '🔎', color: Pal.blue, onTap: _busy ? () {} : _search),
            WideBtn(
              text: 'Сделать видимым',
              emoji: '👀',
              onTap: () async {
                await BtHid.start();
                await BtHid.discoverable();
              },
            ),
          ),
          if (_msg.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 12), child: Text(_msg, style: const TextStyle(color: Pal.muted))),
          if (_devices.isNotEmpty) const SectionTitle('Выбери телевизор'),
          for (final d in _devices)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Box(
                onTap: () => _pick(d),
                child: Row(
                  children: [
                    const Text('📺', style: TextStyle(fontSize: 26)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                          Text(d.bonded ? 'уже сопряжено' : 'рядом', style: const TextStyle(color: Pal.muted, fontSize: 12)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
