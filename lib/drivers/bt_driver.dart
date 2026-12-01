// Пульт через Bluetooth: телефон становится Bluetooth-пультом/клавиатурой.
import 'dart:async';

import '../bt/bt_hid.dart';
import 'driver.dart';

class BtDriver extends RemoteDriver {
  BtDriver(super.device);

  // Кнопки мультимедиа (HID Consumer Page)
  static const Map<RKey, int> _consumer = {
    RKey.power: 0x30,
    RKey.menu: 0x40,
    RKey.home: 0x223,
    RKey.back: 0x224,
    RKey.volUp: 0xE9,
    RKey.volDown: 0xEA,
    RKey.mute: 0xE2,
    RKey.playPause: 0xCD,
    RKey.play: 0xB0,
    RKey.pause: 0xB1,
    RKey.stop: 0xB7,
    RKey.next: 0xB5,
    RKey.prev: 0xB6,
    RKey.forward: 0xB3,
    RKey.rewind: 0xB4,
    RKey.chUp: 0x9C,
    RKey.chDown: 0x9D,
  };

  // Клавиши клавиатуры
  static const Map<RKey, int> _keyboard = {
    RKey.up: 0x52,
    RKey.down: 0x51,
    RKey.left: 0x50,
    RKey.right: 0x4F,
    RKey.ok: 0x28,
    RKey.num1: 0x1E,
    RKey.num2: 0x1F,
    RKey.num3: 0x20,
    RKey.num4: 0x21,
    RKey.num5: 0x22,
    RKey.num6: 0x23,
    RKey.num7: 0x24,
    RKey.num8: 0x25,
    RKey.num9: 0x26,
    RKey.num0: 0x27,
  };

  @override
  String get via => 'Bluetooth';

  @override
  Set<RKey> get supported => {..._consumer.keys, ..._keyboard.keys};

  @override
  List<ExtraAction> get extras => [
        ExtraAction('⌨️', 'Напечатать текст на телевизоре', (t) => _typeText(t),
            askText: 'Латинскими буквами, например: hello'),
      ];

  Future<void> _typeText(String t) async {
    if (!await ensureConnected()) return;
    await BtHid.type(t);
  }

  @override
  Future<void> connect() async {
    if (st == ConnState.connecting) return;
    setState(ConnState.connecting, 'Подключаюсь по Bluetooth…');
    try {
      if (!await BtHid.supported()) {
        fail('Этот телефон не умеет работать Bluetooth-пультом (нужен Android 9 или новее).');
        return;
      }
      if (!await BtHid.hasPermissions()) {
        await BtHid.requestPermissions();
        for (var i = 0; i < 30 && !await BtHid.hasPermissions(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
        if (!await BtHid.hasPermissions()) {
          fail('Разреши приложению доступ к Bluetooth («Устройства поблизости») и нажми «Подключиться».');
          return;
        }
      }
      if (!await BtHid.enabled()) {
        fail('Включи Bluetooth на телефоне и нажми «Подключиться».');
        return;
      }
      await BtHid.start();
      final address = device.extra['btAddress'] ?? '';
      await Future<void>.delayed(const Duration(milliseconds: 800));
      await BtHid.connect(address);
      for (var i = 0; i < 40; i++) {
        final s = await BtHid.state();
        if (s.startsWith('connected')) {
          setState(ConnState.connected, 'Подключено по Bluetooth 🔵');
          return;
        }
        if (i == 16) {
          setState(ConnState.connecting,
              'Если на телевизоре появилось окно «Сопряжение» — нажми «Да» / «Подключить».');
          await BtHid.connect(address);
        }
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      fail('Не подключилось. На телевизоре включи Bluetooth, подтверди сопряжение и нажми «Подключиться» ещё раз.');
    } catch (e) {
      fail(netError(e));
    }
  }

  @override
  Future<void> send(RKey key) async {
    if (!await ensureConnected()) return;
    final c = _consumer[key];
    bool ok;
    if (c != null) {
      ok = await BtHid.consumer(c);
    } else {
      final k = _keyboard[key];
      if (k == null) return;
      ok = await BtHid.key(k);
    }
    if (!ok) {
      final s = await BtHid.state();
      if (!s.startsWith('connected')) {
        setState(ConnState.idle, 'Bluetooth отключился. Нажми любую кнопку — подключусь снова.');
      }
    }
  }

  @override
  void dispose() {
    super.dispose();
  }
}
