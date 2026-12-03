// ИК-передатчик телефона (как у обычного пульта) и база кодов пультов.
import 'dart:convert';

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

  static Future<bool> send(Map<String, dynamic> signal) async {
    final p = encodeIr(signal);
    if (p == null) return false;
    // Приёмник проектора после тишины часто «просыпается» и пропускает первый сигнал.
    // Поэтому сначала короткий пустой импульс (его проектор игнорирует), потом сам код,
    // а для NEC — ещё «удержание кнопки», как у настоящего пульта.
    final proto = signal['p'];
    final isNec = proto == 'NEC' || proto == 'NECext' || (p.pattern.isNotEmpty && p.pattern.first > 8000 && p.pattern.first < 10000);
    var body = List<int>.of(p.pattern);
    if (body.length.isEven) body = body.sublist(0, body.length - 1); // заканчиваем импульсом
    // Samsung: настоящий пульт шлёт кадр минимум дважды — некоторые телевизоры
    // принимают кнопку только со второго кадра.
    final isSamsung = proto == 'Samsung32' ||
        (proto == null && p.pattern.length > 2 && (p.pattern[0] - 4500).abs() < 600 && (p.pattern[1] - 4500).abs() < 600);
    final frameLen = body.fold<int>(0, (s, v) => s + v);
    final pattern = <int>[
      9000, 2250, 560, 45000, // «разбудить» приёмник
      ...body,
      if (isNec) ...[40000, 9000, 2250, 560],
      if (isSamsung) ...[frameLen < 100000 ? 108000 - frameLen : 10000, ...body],
    ];
    try {
      IrPulse.tick.value++;
      await _ch.invokeMethod<bool>('transmit', {'freq': p.frequency, 'pattern': pattern});
      return true;
    } catch (_) {
      return false;
    }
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

  static Future<Map<String, dynamic>> _load() async {
    final cached = _data;
    if (cached != null) return cached;
    final text = await rootBundle.loadString('assets/irdb.json');
    final d = jsonDecode(text) as Map<String, dynamic>;
    _data = d;
    return d;
  }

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
