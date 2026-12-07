// ИК-передатчик телефона (как у обычного пульта) и база кодов пультов.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'ir_codec.dart';

class IrBlaster {
  IrBlaster._();
  static const MethodChannel _ch = MethodChannel('pult/ir');
  static bool? _has;

  static Future<bool> available() async {
    final cached = _has;
    if (cached != null) return cached;
    try {
      final r = await _ch.invokeMethod<bool>('hasIr');
      _has = r ?? false;
    } catch (_) {
      _has = false;
    }
    return _has!;
  }

  /// «Дальний луч»: сигнал повторяется, как у настоящего пульта при удержании кнопки.
  /// Мощность светодиода телефона не изменить, но повторы сильно повышают шанс,
  /// что далёкий или «сонный» приёмник поймает команду.
  static bool boost = true;

  /// Не больше ~1,9 с на одну отправку (больше Android не разрешает).
  static const int _maxUs = 1900000;

  static int _sum(List<int> l) => l.fold<int>(0, (s, v) => s + v);

  /// strong — для важных кнопок (питание): повторов больше.
  static Future<bool> send(Map<String, dynamic> signal, {bool strong = false}) async {
    final b = build(signal, strong: strong);
    if (b == null) return false;
    try {
      IrPulse.tick.value++;
      await _ch.invokeMethod<bool>('transmit', {'freq': b.$1, 'pattern': b.$2});
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Готовый сигнал для передатчика: (частота, импульсы в мкс).
  static (int, List<int>)? build(Map<String, dynamic> signal, {bool strong = false}) {
    final p = encodeIr(signal);
    if (p == null) return null;
    final proto = signal['p'];
    var body = List<int>.of(p.pattern);
    if (body.length.isEven) body = body.sublist(0, body.length - 1); // заканчиваем импульсом
    if (body.isEmpty) return null;
    final frameLen = _sum(body);
    final isNec = proto == 'NEC' || proto == 'NECext' || (proto == null && body.first > 8000 && body.first < 10000);
    final isSamsung = proto == 'Samsung32' ||
        (proto == null && body.length > 2 && (body[0] - 4500).abs() < 600 && (body[1] - 4500).abs() < 600);
    final isRc = proto == 'RC5' || proto == 'RC5X' || proto == 'RC6';
    final isSony = proto == 'SIRC' || proto == 'SIRC15' || proto == 'SIRC20'; // уже 3 кадра внутри

    // Приёмник после тишины часто «просыпается» и пропускает первый сигнал —
    // сначала короткий пустой импульс (его техника игнорирует), потом сам код.
    final pattern = <int>[9000, 2250, 560, 45000, ...body];

    if (isNec) {
      // NEC: дальше только «повтор» (кнопка удерживается) — повторное нажатие не засчитается.
      final reps = boost ? (strong ? 5 : 2) : 1;
      for (var i = 0; i < reps; i++) {
        pattern.addAll([i == 0 ? math.max(108000 - frameLen, 20000) : 96190, 9000, 2250, 560]);
      }
    } else {
      // Остальные: тот же кадр ещё раз через короткую паузу (тоже читается как удержание).
      final int copies;
      final int period;
      if (isSamsung) {
        copies = boost ? (strong ? 3 : 1) : 1;
        period = 108000;
      } else if (isRc) {
        copies = boost ? (strong ? 3 : 1) : 0;
        period = 114000;
      } else if (isSony) {
        copies = boost ? (strong ? 1 : 0) : 0;
        period = frameLen + 25000;
      } else {
        copies = boost ? (strong ? 2 : 1) : 0;
        period = frameLen + 40000;
      }
      final gap = math.max(period - frameLen, 8000);
      for (var i = 0; i < copies; i++) {
        if (_sum(pattern) + gap + frameLen > _maxUs) break;
        pattern.add(gap);
        pattern.addAll(body);
      }
    }
    // слишком длинно (очень длинный «сырой» код) — шлём как есть, без добавок
    final out = _sum(pattern) > _maxUs ? body : pattern;
    return (p.frequency, out);
  }
}

class IrButton {
  final String name;
  final String? key; // power, volUp, … (см. RKey)
  final Map<String, dynamic> signal;
  IrButton(this.name, this.key, this.signal);
}

class IrRemote {
  final String kind; // tv | projector
  final String brand;
  final String model;
  final int index;
  final List<IrButton> buttons;
  IrRemote(this.kind, this.brand, this.model, this.index, this.buttons);

  String get id => '$kind|$brand|$index';

  IrButton? byKey(String key) {
    for (final b in buttons) {
      if (b.key == key) return b;
    }
    return null;
  }
}

class UniversalCode {
  final String brand;
  final String model;
  final Map<String, dynamic> signal;
  UniversalCode(this.brand, this.model, this.signal);
}

class IrDatabase {
  IrDatabase._();
  static Map<String, dynamic>? _data;

  static Future<Map<String, dynamic>>? _loading;

  /// База (~570 КБ) разбирается в фоновом потоке — интерфейс не подтормаживает.
  static Future<Map<String, dynamic>> _load() {
    final cached = _data;
    if (cached != null) return Future.value(cached);
    return _loading ??= () async {
      final text = await rootBundle.loadString('assets/irdb.json');
      Map<String, dynamic> d;
      try {
        d = await compute(_decodeDb, text);
      } catch (_) {
        d = _decodeDb(text);
      }
      _data = d;
      return d;
    }();
  }

  static Map<String, dynamic> _decodeDb(String text) => jsonDecode(text) as Map<String, dynamic>;

  /// Марки: kind = 'tv' или 'projector'.
  static Future<List<String>> brands(String kind) async {
    final d = await _load();
    final m = d[kind] as Map<String, dynamic>;
    final list = m.keys.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  static Future<List<IrRemote>> remotes(String kind, String brand) async {
    final d = await _load();
    final m = d[kind] as Map<String, dynamic>;
    final list = (m[brand] as List?) ?? const [];
    final out = <IrRemote>[];
    for (var i = 0; i < list.length; i++) {
      final r = list[i] as Map<String, dynamic>;
      final buttons = <IrButton>[];
      for (final b in (r['b'] as List)) {
        final mb = Map<String, dynamic>.from(b as Map);
        final name = mb.remove('n') as String;
        final key = mb.remove('k') as String?;
        buttons.add(IrButton(name, key, mb));
      }
      out.add(IrRemote(kind, brand, (r['m'] as String?) ?? 'Пульт ${i + 1}', i, buttons));
    }
    return out;
  }

  static Future<IrRemote?> byId(String id) async {
    final parts = id.split('|');
    if (parts.length != 3) return null;
    final list = await remotes(parts[0], parts[1]);
    final i = int.tryParse(parts[2]) ?? 0;
    return i < list.length ? list[i] : null;
  }

  /// Коды «Вкл/Выкл» всех марок — для автоподбора.
  static Future<List<UniversalCode>> universalPower(String kind) async {
    final d = await _load();
    final list = (d[kind == 'tv' ? 'uTv' : 'uProjector'] as List?) ?? const [];
    return [
      for (final e in list)
        () {
          final m = Map<String, dynamic>.from(e as Map);
          final b = m.remove('b') as String;
          final model = m.remove('m') as String;
          return UniversalCode(b, model, m);
        }(),
    ];
  }
}


/// Счётчик отправленных ИК-сигналов — по нему на экране расходится «волна».
class IrPulse {
  static final ValueNotifier<int> tick = ValueNotifier<int>(0);
}
