// Звуки-приколы: создаются прямо в телефоне (WAV) и играют на телевизоре.
import 'dart:math' as math;
import 'dart:typed_data';

const int _rate = 22050;

class SoundFx {
  final String emoji;
  final String title;
  final List<double> Function() make;
  const SoundFx(this.emoji, this.title, this.make);
}

Uint8List toWav(List<double> samples) {
  final data = ByteData(44 + samples.length * 2);
  void str(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  data.setUint32(4, 36 + samples.length * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little); // PCM
  data.setUint16(22, 1, Endian.little); // моно
  data.setUint32(24, _rate, Endian.little);
  data.setUint32(28, _rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  str(36, 'data');
  data.setUint32(40, samples.length * 2, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    final v = (samples[i].clamp(-1.0, 1.0) * 32000).round();
    data.setInt16(44 + i * 2, v, Endian.little);
  }
  return data.buffer.asUint8List();
}

int _n(double seconds) => (seconds * _rate).round();

/// Тон с плавным началом и концом.
List<double> _tone(double freq, double seconds, {double vol = 0.6, double decay = 0}) {
  final n = _n(seconds);
  final out = List<double>.filled(n, 0);
  for (var i = 0; i < n; i++) {
    final t = i / _rate;
    var env = 1.0;
    if (i < 200) env = i / 200;
    if (n - i < 400) env *= (n - i) / 400;
    if (decay > 0) env *= math.exp(-decay * t);
    out[i] = vol * env * math.sin(2 * math.pi * freq * t);
  }
  return out;
}

List<double> _silence(double seconds) => List<double>.filled(_n(seconds), 0);

List<double> _sweep(double from, double to, double seconds, {double vol = 0.6}) {
  final n = _n(seconds);
  final out = List<double>.filled(n, 0);
  var phase = 0.0;
  for (var i = 0; i < n; i++) {
    final f = from + (to - from) * i / n;
    phase += 2 * math.pi * f / _rate;
    var env = 1.0;
    if (i < 200) env = i / 200;
    if (n - i < 300) env *= (n - i) / 300;
    out[i] = vol * env * math.sin(phase);
  }
  return out;
}

List<double> _siren() {
  final out = <double>[];
  for (var i = 0; i < 3; i++) {
    out..addAll(_sweep(600, 1300, 0.7))..addAll(_sweep(1300, 600, 0.7));
  }
  return out;
}

List<double> _doorbell() {
  List<double> bell(double f, double s) {
    final a = _tone(f, s, vol: 0.5, decay: 2.5);
    final b = _tone(f * 2, s, vol: 0.15, decay: 4);
    return [for (var i = 0; i < a.length; i++) a[i] + b[i]];
  }

  return [...bell(659, 0.8), ...bell(523, 1.4), ..._silence(0.4), ...bell(659, 0.8), ...bell(523, 1.4)];
}

List<double> _alarm() {
  final out = <double>[];
  for (var r = 0; r < 4; r++) {
    for (var i = 0; i < 4; i++) {
      out..addAll(_tone(1000, 0.09, vol: 0.5))..addAll(_silence(0.06));
    }
    out.addAll(_silence(0.4));
  }
  return out;
}

List<double> _laser() {
  final out = <double>[];
  for (var i = 0; i < 4; i++) {
    out..addAll(_sweep(1800, 250, 0.22, vol: 0.5))..addAll(_silence(0.18));
  }
  return out;
}

List<double> _mosquito() {
  final n = _n(5);
  final out = List<double>.filled(n, 0);
  var phase = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / _rate;
    final f = 600 + 40 * math.sin(2 * math.pi * 3 * t) + 25 * math.sin(2 * math.pi * 0.7 * t);
    phase += 2 * math.pi * f / _rate;
    final saw = 2 * ((phase / (2 * math.pi)) % 1.0) - 1;
    final vol = 0.15 + 0.15 * (0.5 + 0.5 * math.sin(2 * math.pi * 0.4 * t));
    out[i] = vol * saw;
  }
  return out;
}

List<double> _knock() {
  final rnd = math.Random(7);
  List<double> hit() {
    final n = _n(0.18);
    return [
      for (var i = 0; i < n; i++)
        () {
          final t = i / _rate;
          final env = math.exp(-28 * t);
          return env * (0.7 * math.sin(2 * math.pi * 110 * t) + 0.3 * (rnd.nextDouble() * 2 - 1));
        }(),
    ];
  }

  return [...hit(), ..._silence(0.12), ...hit(), ..._silence(0.12), ...hit(), ..._silence(0.6), ...hit(), ..._silence(0.12), ...hit()];
}

List<double> _fanfare() {
  return [
    ..._tone(523, 0.18),
    ..._silence(0.03),
    ..._tone(659, 0.18),
    ..._silence(0.03),
    ..._tone(784, 0.18),
    ..._silence(0.03),
    ..._tone(1047, 0.7, decay: 1.5),
  ];
}

List<double> _fail() {
  return [
    ..._tone(392, 0.35),
    ..._tone(370, 0.35),
    ..._tone(349, 0.35),
    ..._sweep(330, 300, 1.0),
  ];
}

List<double> _drumroll() {
  final rnd = math.Random(3);
  final n = _n(2.5);
  final out = List<double>.filled(n, 0);
  for (var i = 0; i < n; i++) {
    final t = i / _rate;
    final beat = (t * 22) % 1.0;
    final env = math.exp(-beat * 9) * (0.3 + 0.5 * t / 2.5);
    out[i] = env * (rnd.nextDouble() * 2 - 1);
  }
  return [...out, ..._tone(110, 0.5, vol: 0.8, decay: 6)];
}

const List<SoundFx> soundFx = [
  SoundFx('🚨', 'Сирена', _siren),
  SoundFx('🔔', 'Звонок в дверь', _doorbell),
  SoundFx('⏰', 'Будильник', _alarm),
  SoundFx('🔫', 'Лазер пиу-пиу', _laser),
  SoundFx('🦟', 'Комар', _mosquito),
  SoundFx('🚪', 'Стук в дверь', _knock),
  SoundFx('🎺', 'Фанфары', _fanfare),
  SoundFx('😢', 'Провал (уа-уа-уа)', _fail),
  SoundFx('🥁', 'Барабанная дробь', _drumroll),
];
