// Пульт через ИК-передатчик телефона (как обычный пульт, без интернета).
import 'dart:async';

import 'dart:convert';

import '../ir/ir.dart';
import '../ir/ir_codec.dart';
import '../models.dart';
import 'driver.dart';

/// Дополнительные имена кнопок пультов проекторов (Epson, NEC и др.),
/// чтобы работали входы HDMI/USB/LAN, «поиск источника», E-Zoom и т.д.
const Map<String, String> _aliases = {
  'sourcesearch': 'nextSource',
  'search': 'nextSource',
  'computer': 'pc',
  'pc': 'pc',
  'computer1': 'pc',
  'video': 'video',
  'hdmi': 'hdmi1',
  'hdmi1': 'hdmi1',
  'hdmi2': 'hdmi2',
  'hdmivideo': 'hdmi1',
  'usb': 'usb',
  'lan': 'lan',
  'network': 'lan',
  'ezoomin': 'zoomIn',
  'ezoomup': 'zoomIn',
  'ezoomout': 'zoomOut',
  'ezoomdown': 'zoomOut',
  'zoomin': 'zoomIn',
  'zoomout': 'zoomOut',
  'blackscreen': 'blank',
  'avmute': 'blank',
  'frezze': 'freeze',
  'freeze': 'freeze',
  'dpadup': 'up',
  'dpaddown': 'down',
  'dpadleft': 'left',
  'dpadright': 'right',
  'clickenter': 'ok',
  'pgup': 'chUp',
  'pgdown': 'chDown',
  'pageup': 'chUp',
  'pagedown': 'chDown',
  'standby': 'powerOff',
  'home': 'home',
  'aspect': 'aspect',
  'colormode': 'colorMode',
  'auto': 'autoAdjust',
};

/// Все функции, которые делает кнопка (из базы + по её названию).
Set<String> keyNamesOf(IrButton b) {
  final out = <String>{};
  final k = b.key;
  if (k != null) out.add(k);
  final n = b.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  final a = _aliases[n];
  if (a != null) out.add(a);
  return out;
}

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

  /// Найденный при настройке «свой» набор кодов проектора (быстро, без лишних сигналов).
  int? get locked {
    final v = int.tryParse(device.extra['irLock'] ?? '');
    if (v == null || v < 0 || v >= _variants.length) return null;
    return v;
  }

  bool get needsSetup => isSmart && device.extra['irKind'] == 'projector' && _variants.length > 1 && locked == null;

  /// Кнопка для проверки варианта: то, что видно на экране.
  static const List<String> _testKeys = ['menu', 'volUp', 'input', 'freeze', 'blank'];

  /// Отправить проверочную кнопку только из варианта i.
  Future<bool> testVariant(int i) async {
    if (_remote == null) await connect();
    if (i < 0 || i >= _variants.length) return false;
    for (final k in _testKeys) {
      for (final b in _variants[i].buttons) {
        if (keyNamesOf(b).contains(k)) return _fire(b);
      }
    }
    return false;
  }

  Future<void> lock(int? i) async {
    if (i == null) {
      device.extra.remove('irLock');
    } else {
      device.extra['irLock'] = '$i';
      _variant = i;
      device.extra['irVariant'] = '$i';
      _build();
    }
    await Storage.instance.save();
  }

  /// Не сработало — попробовать другой набор кодов.
  Future<void> nextVariant() async {
    if (_variants.length < 2) return;
    _variant = (_variant + 1) % _variants.length;
    device.extra['irVariant'] = '$_variant';
    unawaited(Storage.instance.save());
    _build();
    setState(ConnState.connected, 'Код ${_variant + 1} из ${_variants.length}');
  }

  /// Код питания, найденный автоподбором (точно работает с этим устройством).
  IrButton? get _foundPower {
    final j = device.extra['irPower'];
    if (j == null || j.isEmpty) return null;
    try {
      return IrButton('Power', 'power', Map<String, dynamic>.from(jsonDecode(j) as Map));
    } catch (_) {
      return null;
    }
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
        for (final n in keyNamesOf(b)) {
          final k = names[n];
          if (k != null) _keys.putIfAbsent(k, () => b);
        }
      }
    }
    final fp = _foundPower;
    if (fp != null) _keys[RKey.power] = fp;
  }

  /// «Отпечаток» сигнала: форма импульсов без мелких отличий записи.
  /// Две записи одного и того же кода дают одинаковый отпечаток — их шлём один раз.
  static String _sig(Map<String, dynamic> signal) {
    final p = encodeIr(signal);
    if (p == null) return jsonEncode(signal);
    final d = p.pattern;
    var i = 0;
    while (i < d.length && d[i] < 2000) {
      i++;
    }
    final b = StringBuffer();
    for (var j = i; j < d.length && j < i + 80; j++) {
      final v = d[j];
      if (j > i + 2 && v > 6000) break; // конец первого кадра
      b.write(v < 1000 ? 's' : v < 2000 ? 'm' : v < 3500 ? 'L' : 'H');
    }
    return b.toString();
  }

  /// Все разные коды кнопки у всех вариантов (для включения — шлём все).
  /// Коды питания этого устройства (для кнопки в шторке и виджета на рабочем столе).
  List<Map<String, dynamic>> powerSignals() {
    final fp = _foundPower;
    if (fp != null) return [fp.signal];
    final list = isSmart && _variants.length > 1
        ? _all(const ['power'], useLock: false)
        : [if (_keys[RKey.power] != null) _keys[RKey.power]!];
    return [for (final b in list.take(6)) b.signal];
  }

  List<IrButton> _all(List<String> keyNames, {bool useLock = true}) {
    final out = <IrButton>[];
    final seen = <String>{};
    final l = useLock ? locked : null;
    if (l != null) {
      // Свой пульт найден — шлём только его код (быстро и без двойных нажатий).
      for (final n in keyNames) {
        for (final b in _variants[l].buttons) {
          if (keyNamesOf(b).contains(n)) return [b];
        }
      }
    }
    final order = <IrRemote>[
      if (_variants.isNotEmpty) _variants[_variant],
      for (var i = 0; i < _variants.length; i++)
        if (i != _variant) _variants[i],
    ];
    for (final r in order) {
      for (final b in r.buttons) {
        if (!keyNamesOf(b).any(keyNames.contains)) continue;
        if (seen.add(_sig(b.signal))) out.add(b);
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
    // У проекторов «Вкл» и «Выкл» — разные действия (выключение — двойное нажатие).
    // У телевизоров одна кнопка-переключатель: отдельные «Вкл»/«Выкл» только путают.
    if (s.contains(RKey.power) && device.extra['irKind'] == 'projector') {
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
  List<String> get namedButtons {
    if (!isSmart || _variants.isEmpty) return [for (final b in _remote?.buttons ?? const <IrButton>[]) b.name];
    // Умный пульт: кнопки всех вариантов без повторов (по смыслу названия).
    final seen = <String>{};
    final out = <String>[];
    for (final r in _ordered) {
      for (final b in r.buttons) {
        if (seen.add(_norm(b.name))) out.add(b.name);
      }
    }
    return out;
  }

  static String _norm(String n) {
    final k = n.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return _aliases[k] ?? k;
  }

  List<IrRemote> get _ordered => [
        if (_variants.isNotEmpty) _variants[_variant],
        for (var i = 0; i < _variants.length; i++)
          if (i != _variant) _variants[i],
      ];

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
      int mapped(IrRemote r) => r.buttons.where((b) => keyNamesOf(b).isNotEmpty).length;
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

  Future<bool> _fire(IrButton b, {bool strong = false}) async {
    final ok = await IrBlaster.send(b.signal, strong: strong);
    if (!ok) fail('Не получилось отправить сигнал. ИК-передатчик занят или выключен.');
    return ok;
  }

  @override
  Future<void> send(RKey key) async {
    if (_remote == null) {
      await connect();
      if (_remote == null) return;
    }
    if (isSmart && device.extra['irKind'] == 'projector') {
      // Проекторы одной марки бывают с разными пультами. Шлём все разные коды кнопки
      // по очереди — проектор реагирует только на свой.
      final names = switch (key) {
        RKey.power => const ['power', 'powerOn'],
        RKey.powerOn => const ['powerOn', 'power'],
        RKey.powerOff => const ['powerOff', 'power'],
        RKey.play || RKey.pause => [key.name, 'playPause'],
        RKey.picMuteOn || RKey.picMuteOff => const ['blank'],
        RKey.freezeOn || RKey.freezeOff => const ['freeze'],
        _ => [key.name],
      };
      // Питание — всегда все коды (это самое важное и уже проверено, что работает).
      final isPower = key == RKey.power || key == RKey.powerOn || key == RKey.powerOff;
      final fp = _foundPower;
      final all = isPower && fp != null ? [fp] : _all(names, useLock: !isPower);
      if (all.isEmpty) return;
      final strong = isPower && all.length <= 4;
      if (key == RKey.powerOff) {
        // выключение: два нажатия (проектор переспрашивает)
        for (var n = 0; n < 2; n++) {
          for (final b in all) {
            if (!await _fire(b, strong: strong)) return;
            await Future<void>.delayed(const Duration(milliseconds: 150));
          }
          if (n == 0) await Future<void>.delayed(const Duration(milliseconds: 1200));
        }
        return;
      }
      for (final b in all) {
        if (!await _fire(b, strong: strong)) return;
        await Future<void>.delayed(const Duration(milliseconds: 70));
      }
      return;
    }
    // Телевизор: одна кнопка питания (переключатель). Шлём её ОДИН раз —
    // двойное нажатие выключает и сразу включает обратно. Для «умного» пульта марки
    // шлём коды питания всех пультов этой марки: телевизор отзовётся только на свой.
    final tvPower = device.extra['irKind'] != 'projector' &&
        (key == RKey.power || ((key == RKey.powerOn || key == RKey.powerOff) && !_keys.containsKey(key)));
    if (tvPower) {
      final fp = _foundPower;
      final codes = fp != null
          ? [fp]
          : isSmart && _variants.length > 1
          ? _all(const ['power'], useLock: false)
          : [if (_keys[RKey.power] != null) _keys[RKey.power]!];
      if (codes.isEmpty && _keys[key] != null) codes.add(_keys[key]!);
      for (var i = 0; i < codes.length; i++) {
        if (i > 0) await Future<void>.delayed(const Duration(milliseconds: 220));
        if (!await _fire(codes[i], strong: codes.length <= 4)) return;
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
            // Проекторы выключаются двумя нажатиями (второе — подтверждение)
            final p = _keys[RKey.power];
            if (p != null && await _fire(p, strong: true)) {
              await Future<void>.delayed(const Duration(milliseconds: 1500));
              await _fire(p, strong: true);
            }
            return;
          }
        default:
          b = null;
      }
    }
    if (b == null) return;
    await _fire(b, strong: key == RKey.power || key == RKey.powerOn);
  }

  @override
  Future<void> pressNamed(String name) async {
    if (_remote == null) {
      await connect();
    }
    if (isSmart && _variants.isNotEmpty) {
      final want = _norm(name);
      final l = locked;
      if (l != null) {
        for (final b in _variants[l].buttons) {
          if (_norm(b.name) == want) {
            await _fire(b);
            return;
          }
        }
      }
      final seen = <String>{};
      for (final r in _ordered) {
        for (final b in r.buttons) {
          if (_norm(b.name) != want || !seen.add(_sig(b.signal))) continue;
          if (!await _fire(b)) return;
          await Future<void>.delayed(const Duration(milliseconds: 150));
        }
      }
      return;
    }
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


/// Понятное русское название кнопки ИК-пульта.
String irLabel(String name) {
  final k = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  const m = {
    'power': 'Питание',
    'standby': 'Ожидание',
    'sourcesearch': 'Поиск источника',
    'source': 'Источник',
    'sources': 'Источник',
    'computer': 'Компьютер',
    'pc': 'Компьютер',
    'video': 'Видео',
    'svideo': 'S-Video',
    'hdmi': 'HDMI',
    'hdmi1': 'HDMI 1',
    'hdmi2': 'HDMI 2',
    'usb': 'USB',
    'lan': 'LAN',
    'menu': 'Меню',
    'esc': 'Назад',
    'back': 'Назад',
    'enter': 'OK',
    'ok': 'OK',
    'clickenter': 'OK',
    'up': '▲',
    'down': '▼',
    'left': '◀',
    'right': '▶',
    'dpadup': '▲',
    'dpaddown': '▼',
    'dpadleft': '◀',
    'dpadright': '▶',
    'pageup': 'Стр. вверх',
    'pagedown': 'Стр. вниз',
    'pgup': 'Стр. вверх',
    'pgdown': 'Стр. вниз',
    'ezoomin': 'Увеличить',
    'ezoomout': 'Уменьшить',
    'ezoomup': 'Увеличить',
    'ezoomdown': 'Уменьшить',
    'zoomin': 'Зум +',
    'zoomout': 'Зум −',
    'volup': 'Громче',
    'voldown': 'Тише',
    'voldn': 'Тише',
    'mute': 'Без звука',
    'avmute': 'Чёрный экран',
    'blackscreen': 'Чёрный экран',
    'freeze': 'Стоп-кадр',
    'frezze': 'Стоп-кадр',
    'help': 'Помощь',
    'auto': 'Авто',
    'aspect': 'Формат',
    'colormode': 'Режим цвета',
    'home': 'Домой',
    'split': 'Два экрана',
    'splitscreen': 'Два экрана',
    'pointer': 'Указка',
    'user': 'Польз.',
    'default': 'Сброс',
    'play': 'Пуск',
    'pause': 'Пауза',
    'stop': 'Стоп',
  };
  return m[k] ?? name.replaceAll('_', ' ');
}
