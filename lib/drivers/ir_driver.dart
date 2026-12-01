// Пульт через ИК-передатчик телефона (как обычный пульт, без интернета).
import 'dart:async';

import '../ir/ir.dart';
import 'driver.dart';

class IrDriver extends RemoteDriver {
  IrDriver(super.device);

  IrRemote? _remote;
  final Map<RKey, IrButton> _keys = <RKey, IrButton>{};

  @override
  String get via => 'ИК';

  @override
  Set<RKey> get supported {
    final s = _keys.keys.toSet();
    if (s.contains(RKey.playPause)) {
      s.add(RKey.play);
      s.add(RKey.pause);
    }
    if (s.contains(RKey.power)) {
      s.add(RKey.powerOn);
      s.add(RKey.powerOff);
    }
    if (s.contains(RKey.blank)) {
      s.add(RKey.picMuteOn);
      s.add(RKey.picMuteOff);
    }
    if (s.contains(RKey.freeze)) {
      s.add(RKey.freezeOn);
      s.add(RKey.freezeOff);
    }
    return s;
  }

  @override
  List<String> get namedButtons => [for (final b in _remote?.buttons ?? const <IrButton>[]) b.name];

  @override
  Future<void> connect() async {
    setState(ConnState.connecting);
    if (!await IrBlaster.available()) {
      fail('В этом телефоне нет ИК-передатчика (инфракрасного «глазка»). '
          'Попробуй Wi-Fi или Bluetooth.');
      return;
    }
    final r = await IrDatabase.byId(device.extra['irRemote'] ?? '');
    if (r == null) {
      fail('Пульт не найден. Удали устройство и добавь заново.');
      return;
    }
    _remote = r;
    _keys.clear();
    final names = RKey.values.asNameMap();
    for (final b in r.buttons) {
      final k = b.key == null ? null : names[b.key!];
      if (k != null) _keys.putIfAbsent(k, () => b);
    }
    setState(ConnState.connected, 'Направь телефон верхним краем на технику 📡');
  }

  Future<bool> _fire(IrButton b) async {
    final ok = await IrBlaster.send(b.signal);
    if (!ok) fail('Не получилось отправить сигнал. ИК-передатчик занят или выключен.');
    return ok;
  }

  @override
  Future<void> send(RKey key) async {
    if (_remote == null) {
      await connect();
      if (_remote == null) return;
    }
    var b = _keys[key];
    if (b == null) {
      switch (key) {
        case RKey.play:
        case RKey.pause:
          b = _keys[RKey.playPause];
        case RKey.powerOn:
          b = _keys[RKey.power];
        case RKey.picMuteOn:
        case RKey.picMuteOff:
          b = _keys[RKey.blank];
        case RKey.freezeOn:
        case RKey.freezeOff:
          b = _keys[RKey.freeze];
        case RKey.powerOff:
          {
            // Многие проекторы выключаются двумя нажатиями
            final p = _keys[RKey.power];
            if (p != null && await _fire(p)) {
              await Future<void>.delayed(const Duration(milliseconds: 1500));
              await _fire(p);
            }
            return;
          }
        default:
          b = null;
      }
    }
    if (b == null) return;
    await _fire(b);
  }

  @override
  Future<void> pressNamed(String name) async {
    final r = _remote;
    if (r == null) return;
    for (final b in r.buttons) {
      if (b.name == name) {
        await _fire(b);
        return;
      }
    }
  }
}
