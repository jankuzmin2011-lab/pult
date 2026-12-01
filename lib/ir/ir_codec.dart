// Превращает коды ИК-пульта (протокол + адрес + команда) в импульсы для ИК-передатчика.
// Тайминги и порядок битов — как в прошивке Flipper Zero (из её базы взяты коды).

class IrPattern {
  final int frequency;
  final List<int> pattern; // микросекунды: свет, пауза, свет, …
  const IrPattern(this.frequency, this.pattern);
}

/// Импульсно-паузная модуляция, биты младшим вперёд.
List<int> _pdwm({
  required List<int> bytes,
  required int bits,
  required int headMark,
  required int headSpace,
  required int bit1Mark,
  required int bit1Space,
  required int bit0Mark,
  required int bit0Space,
  required bool stopBit,
}) {
  final out = <int>[headMark, headSpace];
  for (var i = 0; i < bits; i++) {
    final one = ((bytes[i ~/ 8] >> (i % 8)) & 1) == 1;
    out.add(one ? bit1Mark : bit0Mark);
    out.add(one ? bit1Space : bit0Space);
  }
  if (stopBit) {
    out.add(bit1Mark);
  } else {
    out.removeLast(); // последняя пауза не нужна
  }
  return out;
}

List<int> _le(int value, int count) => [for (var i = 0; i < count; i++) (value >> (8 * i)) & 0xFF];

/// Манчестерский код: список уровней по полубитам → длительности.
List<int> _manchester(List<bool> halves, List<int> durations) {
  final out = <int>[];
  bool? level;
  for (var i = 0; i < halves.length; i++) {
    if (level == halves[i] && out.isNotEmpty) {
      out[out.length - 1] += durations[i];
    } else {
      out.add(durations[i]);
      level = halves[i];
    }
  }
  return out;
}

List<int> _rc5(int address, int command, bool extended, bool toggle) {
  final bits = <bool>[
    true,
    extended ? ((command >> 6) & 1) == 0 : true,
    toggle,
    for (var i = 4; i >= 0; i--) ((address >> i) & 1) == 1,
    for (var i = 5; i >= 0; i--) ((command >> i) & 1) == 1,
  ];
  final halves = <bool>[];
  final durs = <int>[];
  for (final b in bits) {
    // RC5: «1» = пауза→свет, «0» = свет→пауза
    halves..add(!b)..add(b);
    durs..add(889)..add(889);
  }
  // начинаем со света
  while (halves.isNotEmpty && !halves.first) {
    halves.removeAt(0);
    durs.removeAt(0);
  }
  final out = _manchester(halves, durs);
  if (out.length.isEven) out.removeLast();
  return out;
}

List<int> _rc6(int address, int command, bool toggle) {
  final halves = <bool>[true, false];
  final durs = <int>[2666, 889];
  void bit(bool b, int t) {
    // RC6: «1» = свет→пауза, «0» = пауза→свет
    halves..add(b)..add(!b);
    durs..add(t)..add(t);
  }

  bit(true, 444); // старт
  bit(false, 444);
  bit(false, 444);
  bit(false, 444); // режим 0
  bit(toggle, 889); // бит-переключатель двойной длины
  for (var i = 7; i >= 0; i--) {
    bit(((address >> i) & 1) == 1, 444);
  }
  for (var i = 7; i >= 0; i--) {
    bit(((command >> i) & 1) == 1, 444);
  }
  final out = _manchester(halves, durs);
  if (out.length.isEven) out.removeLast();
  return out;
}

bool _toggle = false;

/// Сигнал из базы: {"p": протокол, "a": адрес, "c": команда} или {"f": частота, "d": [импульсы]}.
IrPattern? encodeIr(Map<String, dynamic> s) {
  final raw = s['d'];
  if (raw is List) {
    final f = (s['f'] as num?)?.toInt() ?? 38000;
    return IrPattern(f, [for (final v in raw) (v as num).toInt()]);
  }
  final p = s['p'] as String?;
  final a = (s['a'] as num?)?.toInt() ?? 0;
  final c = (s['c'] as num?)?.toInt() ?? 0;
  switch (p) {
    case 'NEC':
      return IrPattern(
          38000,
          _pdwm(
            bytes: [a & 0xFF, (~a) & 0xFF, c & 0xFF, (~c) & 0xFF],
            bits: 32,
            headMark: 9000,
            headSpace: 4500,
            bit1Mark: 560,
            bit1Space: 1690,
            bit0Mark: 560,
            bit0Space: 560,
            stopBit: true,
          ));
    case 'NECext':
      return IrPattern(
          38000,
          _pdwm(
            bytes: [..._le(a & 0xFFFF, 2), ..._le(c & 0xFFFF, 2)],
            bits: 32,
            headMark: 9000,
            headSpace: 4500,
            bit1Mark: 560,
            bit1Space: 1690,
            bit0Mark: 560,
            bit0Space: 560,
            stopBit: true,
          ));
    case 'Samsung32':
      return IrPattern(
          38000,
          _pdwm(
            bytes: [a & 0xFF, a & 0xFF, c & 0xFF, (~c) & 0xFF],
            bits: 32,
            headMark: 4500,
            headSpace: 4500,
            bit1Mark: 550,
            bit1Space: 1650,
            bit0Mark: 550,
            bit0Space: 550,
            stopBit: true,
          ));
    case 'SIRC':
    case 'SIRC15':
    case 'SIRC20':
      {
      final int bits;
      final int data;
      if (p == 'SIRC') {
        bits = 12;
        data = (c & 0x7F) | ((a & 0x1F) << 7);
      } else if (p == 'SIRC15') {
        bits = 15;
        data = (c & 0x7F) | ((a & 0xFF) << 7);
      } else {
        bits = 20;
        data = (c & 0x7F) | ((a & 0x1FFF) << 7);
      }
      final frame = _pdwm(
        bytes: _le(data, 3),
        bits: bits,
        headMark: 2400,
        headSpace: 600,
        bit1Mark: 1200,
        bit1Space: 600,
        bit0Mark: 600,
        bit0Space: 600,
        stopBit: false,
      );
      // Sony требует 3 повтора, период 45 мс
      final frameLen = frame.fold<int>(0, (s, v) => s + v);
      final gap = 45000 - frameLen > 5000 ? 45000 - frameLen : 10000;
      return IrPattern(40000, [...frame, gap, ...frame, gap, ...frame]);
      }
    case 'Kaseikyo':
      {
      final vendor = (a >> 8) & 0xFFFF;
      final id = (a >> 24) & 3;
      final genre1 = (a >> 4) & 0xF;
      final genre2 = a & 0xF;
      final d0 = vendor & 0xFF;
      final d1 = (vendor >> 8) & 0xFF;
      var parity = d0 ^ d1;
      parity = (parity & 0xF) ^ (parity >> 4);
      final d2 = (parity & 0xF) | (genre1 << 4);
      final d3 = (genre2 & 0xF) | ((c & 0xF) << 4);
      final d4 = ((id << 6) | ((c >> 4) & 0x3F)) & 0xFF;
      final d5 = d2 ^ d3 ^ d4;
      return IrPattern(
          37000,
          _pdwm(
            bytes: [d0, d1, d2 & 0xFF, d3 & 0xFF, d4, d5 & 0xFF],
            bits: 48,
            headMark: 3456,
            headSpace: 1728,
            bit1Mark: 432,
            bit1Space: 1296,
            bit0Mark: 432,
            bit0Space: 432,
            stopBit: true,
          ));
      }
    case 'RCA':
      {
      final data = (a & 0xF) | ((c & 0xFF) << 4) | (((~a) & 0xF) << 12) | (((~c) & 0xFF) << 16);
      return IrPattern(
          38000,
          _pdwm(
            bytes: _le(data, 3),
            bits: 24,
            headMark: 4000,
            headSpace: 4000,
            bit1Mark: 500,
            bit1Space: 2000,
            bit0Mark: 500,
            bit0Space: 1000,
            stopBit: true,
          ));
      }
    case 'RC5':
    case 'RC5X':
      _toggle = !_toggle;
      return IrPattern(36000, _rc5(a, c, p == 'RC5X', _toggle));
    case 'RC6':
      _toggle = !_toggle;
      return IrPattern(36000, _rc6(a, c, _toggle));
  }
  return null;
}
