// Пульт через ИК-передатчик телефона (как обычный пульт, без интернета).
import 'dart:async';

import 'dart:convert';

import '../ir/ir.dart';
import '../models.dart';
import 'driver.dart';

class IrDriver extends RemoteDriver {
  IrDriver(super.device);

  IrRemote? _remote;
  final Map<RKey, IrButton> _keys = <RKey, IrButton>{};

  /// «Умный» пульт бренда: все варианты кодов (например, все пульты Epson).
  List<IrRemote> _variants = const [];
  int _variant = 0;

  bool get isSmart => (device.extra['irRemote'] ?? '').endsWith('|smart');
  int get variantCount => _variants.length;
  int get variant => _variant;

  /// Не сработало — попробовать другой набор кодов.
  Future<void> nextVariant() async {
    if (_variants.length < 2) return;
    _variant = (_variant + 1) % _variants.length;
    device.extra['irVariant'] = '$_variant';
    unawaited(Storage.instance.save());
    _build();
    setState(ConnState.connected, 'Код ${_variant + 1} из ${_variants.length}');
  }

  void _build() {
    final names = RKey.values.asNameMap();
    _keys.clear();
    final order = <IrRemote>[
      if (_variants.isNotEmpty) _variants[_variant],
      for (var i = 0; i < _variants.length; i++)
        if (i != _variant) _variants[i],
    ];
    if (order.isEmpty && _remote != null) order.add(_remote!);
    _remote = order.isEmpty ? _remote : order.first;
    for (final r in order) {
      for (final b in r.buttons) {
        final k = b.key == null ? null : names[b.key!];
        if (k != null) _keys.putIfAbsent(k, () => b);
      }
    }
  }

  /// Все разные коды кнопки у всех вариантов (для включения — шлём все).
  List<IrButton> _all(List<String> keyNames) {
    final out = <IrButton>[];
    final seen = <String>{};
    final order = <IrRemote>[
      if (_variants.isNotEmpty) _variants[_variant],
      for (var i = 0; i < _variants.length; i++)
        if (i != _variant) _variants[i],
    ];
    for (final r in order) {
      for (final b in r.buttons) {
        if (b.key == null || !keyNames.contains(b.key)) continue;
        if (seen.add(jsonEncode(b.signal))) out.add(b);
      }
    }
    return out;
  }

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
    final id = device.extra['irRemote'] ?? '';
    if (isSmart) {
      final parts = id.split('|');
      final list = await IrDatabase.remotes(parts[0], parts[1]);
      if (list.isEmpty) {
        fail('Коды для ${parts[1]} не найдены.');
        return;
      }
      int mapped(IrRemote r) => r.buttons.where((b) => b.key != null).length;
      _variants = [...list]..sort((a, b) => mapped(b).compareTo(mapped(a)));
      _variant = (int.tryParse(device.extra['irVariant'] ?? '0') ?? 0).clamp(0, _variants.length - 1).toInt();
      _build();
      setState(ConnState.connected, 'Наведите телефон на ${parts[1]}');
      return;
    }
    final r = await IrDatabase.byId(id);
    if (r == null) {
      fail('Пульт не найден. Удали устройство и добавь заново.');
      return;
    }
    _remote = r;
    _variants = const [];
    _build();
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
    if (isSmart && device.extra['irKind'] == 'projector' && (key == RKey.power || key == RKey.powerOn)) {
      // Включение — самое важное: шлём все известные коды бренда по очереди.
      final all = _all(key == RKey.powerOn ? const ['powerOn', 'power'] : const ['power', 'powerOn']);
      for (final b in all) {
        if (!await _fire(b)) return;
        await Future<void>.delayed(const Duration(milliseconds: 180));
      }
      return;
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
            final p = _keys[RKey.powerOff] ?? _keys[RKey.power];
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


/// Запасной ИК для проекторов Epson и NEC, подключённых по Wi-Fi:
/// если сеть не отвечает (проектор выключен или в другой сети) — шлём ИК.
class IrFallback {
  static final Map<String, IrDriver> _cache = <String, IrDriver>{};

  static String? brandOf(Device d) {
    if (d.type == DeviceType.epson) return 'Epson';
    if (d.type == DeviceType.nec) return 'NEC';
    final b = d.extra['brand'];
    return b;
  }

  static Future<bool> available(Device d) async => brandOf(d) != null && await IrBlaster.available();

  static Future<bool> send(Device d, RKey k) async {
    final b = brandOf(d);
    if (b == null || !await IrBlaster.available()) return false;
    final drv = _cache.putIfAbsent(
      b,
      () => IrDriver(Device(
        id: 'ir-$b',
        name: b,
        ip: '',
        type: DeviceType.ir,
        extra: {'irRemote': 'projector|$b|smart', 'irKind': 'projector'},
      )),
    );
    try {
      await drv.send(k);
      return drv.st != ConnState.error;
    } catch (_) {
      return false;
    }
  }
}
