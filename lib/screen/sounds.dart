// Звуки-приколы: создаются прямо в телефоне (WAV) и играют на телевизоре.
import 'dart:math' as math;
import 'dart:typed_data';

const int _rate = 32000;

class SoundFx {
  final String emoji;
  final String title;
  final List<double> Function() make;
  final bool room; // лёгкое эхо комнаты
  const SoundFx(this.emoji, this.title, this.make, {this.room = true});
}

final Map<String, Uint8List> _cache = <String, Uint8List>{};

/// Готовый WAV (считается один раз, потом берётся из памяти — бережёт батарею).
Uint8List cachedWav(SoundFx s) => _cache.putIfAbsent(s.title, () => toWav(master(s.make(), room: s.room)));

/// «Мастеринг»: убираем щелчки, мягко насыщаем, добавляем лёгкое эхо и выравниваем громкость.
List<double> master(List<double> input, {bool room = true}) {
  final n = input.length;
  if (n == 0) return input;
  final x = List<double>.of(input);
  // убрать постоянную составляющую
  var prevX = 0.0;
  var prevY = 0.0;
  for (var i = 0; i < n; i++) {
    final y = x[i] - prevX + 0.995 * prevY;
    prevX = x[i];
    prevY = y;
    x[i] = y;
  }
  if (room) {
    // Простой ревербератор Шрёдера: 4 гребёнки + 2 всепропускающих
    final combs = [0.0297, 0.0371, 0.0411, 0.0437].map((d) => (d * _rate).round()).toList();
    final wet = List<double>.filled(n, 0);
    for (final d in combs) {
      final buf = List<double>.filled(d, 0);
      var idx = 0;
      for (var i = 0; i < n; i++) {
        final out = buf[idx];
        buf[idx] = x[i] + out * 0.72;
        idx = (idx + 1) % d;
        wet[i] += out * 0.25;
      }
    }
    for (final d in [(0.005 * _rate).round(), (0.0017 * _rate).round()]) {
      final buf = List<double>.filled(d, 0);
      var idx = 0;
      for (var i = 0; i < n; i++) {
        final b = buf[idx];
        final y = -0.7 * wet[i] + b;
        buf[idx] = wet[i] + 0.7 * y;
        idx = (idx + 1) % d;
        wet[i] = y;
      }
    }
    for (var i = 0; i < n; i++) {
      x[i] = x[i] * 0.88 + wet[i] * 0.16;
    }
  }
  // мягкое насыщение и нормализация
  var peak = 0.0;
  for (var i = 0; i < n; i++) {
    final v = x[i] * 1.4;
    final e = math.exp(2 * v);
    x[i] = (e - 1) / (e + 1); // tanh
    final a = x[i].abs();
    if (a > peak) peak = a;
  }
  final gain = peak > 0 ? 0.92 / peak : 1.0;
  final fadeIn = math.min(n, (0.004 * _rate).round());
  final fadeOut = math.min(n, (0.015 * _rate).round());
  for (var i = 0; i < n; i++) {
    var g = gain;
    if (i < fadeIn) g *= i / fadeIn;
    if (n - i < fadeOut) g *= (n - i) / fadeOut;
    x[i] *= g;
  }
  return x;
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

// ---------- Пердёж и другие смешные звуки ----------

/// Синтез «пука»: щелчки-«хлопки» клапана с плавающей частотой → резонанс → шум воздуха.
List<double> _fartCore({
  required double seconds,
  required double f0,
  required double f1,
  double wet = 0.25,
  double flutter = 22,
  double sputter = 0,
  int seed = 1,
  double vol = 0.9,
}) {
  final rnd = math.Random(seed);
  final n = _n(seconds);
  final out = List<double>.filled(n, 0);
  var jitter = 0.0;
  var jitterTarget = 0.0;
  var nextPulse = 0.0;
  var pulseStart = 0;
  var pulseAmp = 0.0;
  // полосовой фильтр (резонанс «тела»)
  var b0 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0, a0 = 1.0;
  var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0;
  var noiseLp = 0.0;
  var lp = 0.0;
  var gate = 1.0;
  var gateTarget = 1.0;
  for (var i = 0; i < n; i++) {
    final t = i / _rate;
    final pr = i / n;
    if (i % 256 == 0) {
      jitterTarget = (rnd.nextDouble() - 0.5) * 0.45;
      final f = (f0 + (f1 - f0) * pr) * (1 + jitter);
      final fc = (f * 2.4).clamp(140.0, 520.0);
      final w0 = 2 * math.pi * fc / _rate;
      final alpha = math.sin(w0) / (2 * 1.3);
      b0 = alpha;
      b2 = -alpha;
      a0 = 1 + alpha;
      a1 = -2 * math.cos(w0);
      a2 = 1 - alpha;
      if (sputter > 0) gateTarget = rnd.nextDouble() < sputter ? 0.1 : 1.0;
    }
    jitter += (jitterTarget - jitter) * 0.002;
    gate += (gateTarget - gate) * 0.01;
    final f = (f0 + (f1 - f0) * pr) * (1 + jitter);
    if (i >= nextPulse) {
      pulseStart = i;
      pulseAmp = 0.55 + 0.45 * rnd.nextDouble();
      nextPulse = i + _rate / f * (1 + (rnd.nextDouble() - 0.5) * 0.18);
    }
    final exc = pulseAmp * math.exp(-(i - pulseStart) / (_rate * 0.0022));
    final y = (b0 * exc + b2 * x2 - a1 * y1 - a2 * y2) / a0;
    x2 = x1;
    x1 = exc;
    y2 = y1;
    y1 = y;
    noiseLp += 0.06 * ((rnd.nextDouble() * 2 - 1) - noiseLp);
    final flap = 0.6 + 0.4 * math.sin(2 * math.pi * (flutter + 5 * math.sin(t * 2.7)) * t);
    var env = 1.0;
    if (t < 0.015) env = t / 0.015;
    if (pr > 0.7) env *= (1 - pr) / 0.3;
    final v = (y * 4.5 + exc * 0.25 + noiseLp * 2.5 * wet) * flap * env * gate;
    lp += 0.35 * (v - lp);
    out[i] = (vol * lp).clamp(-1.0, 1.0).toDouble();
  }
  return out;
}

List<double> _fartShort() => _fartCore(seconds: 0.45, f0: 120, f1: 85, seed: 2);
List<double> _fartLong() => _fartCore(seconds: 2.4, f0: 95, f1: 48, seed: 3, flutter: 18);
List<double> _fartWet() => _fartCore(seconds: 1.3, f0: 80, f1: 55, wet: 0.9, sputter: 0.35, seed: 4);
List<double> _fartSqueak() => _fartCore(seconds: 0.9, f0: 260, f1: 170, wet: 0.1, seed: 5, flutter: 30);
List<double> _fartThunder() => _fartCore(seconds: 1.8, f0: 60, f1: 34, wet: 0.5, seed: 6, flutter: 14, vol: 1);
List<double> _fartTriple() => [
      ..._fartCore(seconds: 0.35, f0: 110, f1: 90, seed: 7),
      ..._silence(0.15),
      ..._fartCore(seconds: 0.3, f0: 130, f1: 100, seed: 8),
      ..._silence(0.2),
      ..._fartCore(seconds: 0.9, f0: 100, f1: 60, seed: 9),
    ];
List<double> _fartMachineGun() => [
      for (var i = 0; i < 9; i++) ...[
        ..._fartCore(seconds: 0.12, f0: 115 + i * 4.0, f1: 95, seed: 20 + i),
        ..._silence(0.05),
      ],
    ];
List<double> _fartSlow() => _fartCore(seconds: 3.5, f0: 75, f1: 40, wet: 0.35, sputter: 0.2, seed: 11, flutter: 10);
List<double> _balloon() {
  final n = _n(1.8);
  final out = List<double>.filled(n, 0);
  var phase = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / _rate;
    final pr = i / n;
    final f = 520 - 380 * pr + 30 * math.sin(2 * math.pi * 18 * t);
    phase += 2 * math.pi * f / _rate;
    final saw = 2 * ((phase / (2 * math.pi)) % 1.0) - 1;
    out[i] = 0.35 * saw * (pr > 0.9 ? (1 - pr) / 0.1 : 1);
  }
  return out;
}

List<double> _burp() => _fartCore(seconds: 0.9, f0: 140, f1: 95, wet: 0.15, seed: 31, flutter: 40);

List<double> _square(double f, double seconds, {double vol = 0.25}) {
  final n = _n(seconds);
  return [
    for (var i = 0; i < n; i++) (math.sin(2 * math.pi * f * i / _rate) >= 0 ? vol : -vol) * (n - i < 300 ? (n - i) / 300 : 1),
  ];
}

List<double> _police() => [
      for (var r = 0; r < 4; r++) ...[..._tone(650, 0.45, vol: 0.5), ..._tone(950, 0.45, vol: 0.5)],
    ];
List<double> _ambulance() {
  final out = <double>[];
  for (var r = 0; r < 6; r++) {
    out..addAll(_sweep(700, 1500, 0.25))..addAll(_sweep(1500, 700, 0.25));
  }
  return out;
}

List<double> _smokeAlarm() => [
      for (var r = 0; r < 3; r++) ...[
        for (var i = 0; i < 3; i++) ...[..._tone(3100, 0.45, vol: 0.4), ..._silence(0.08)],
        ..._silence(0.8),
      ],
    ];
List<double> _phone() {
  final out = <double>[];
  for (var r = 0; r < 3; r++) {
    final n = _n(1.6);
    for (var i = 0; i < n; i++) {
      final t = i / _rate;
      final on = (t * 20).floor().isEven ? 1.0 : 0.4;
      out.add(0.3 * on * (math.sin(2 * math.pi * 440 * t) + math.sin(2 * math.pi * 480 * t)));
    }
    out.addAll(_silence(1.2));
  }
  return out;
}

List<double> _cuckoo() => [
      for (var r = 0; r < 4; r++) ...[..._tone(784, 0.28, decay: 3), ..._tone(622, 0.45, decay: 3), ..._silence(0.3)],
    ];
List<double> _boing() {
  final n = _n(1.0);
  var phase = 0.0;
  return [
    for (var i = 0; i < n; i++)
      () {
        final t = i / _rate;
        final f = 220 + 160 * math.sin(2 * math.pi * 9 * t) * math.exp(-3 * t);
        phase += 2 * math.pi * f / _rate;
        return 0.6 * math.sin(phase) * math.exp(-2.5 * t);
      }(),
  ];
}

List<double> _slideUp() => _sweep(300, 2000, 1.0, vol: 0.5);
List<double> _slideDown() => _sweep(2000, 250, 1.0, vol: 0.5);
List<double> _ufo() {
  final n = _n(3);
  var phase = 0.0;
  return [
    for (var i = 0; i < n; i++)
      () {
        final t = i / _rate;
        final f = 900 + 400 * math.sin(2 * math.pi * 7 * t);
        phase += 2 * math.pi * f / _rate;
        return 0.4 * math.sin(phase);
      }(),
  ];
}

List<double> _robot() {
  final rnd = math.Random(12);
  return [
    for (var i = 0; i < 14; i++) ..._square(300 + rnd.nextInt(1200).toDouble(), 0.09),
  ];
}

List<double> _heartbeat() {
  List<double> thump(double f) => _tone(f, 0.18, vol: 0.9, decay: 18);
  return [for (var i = 0; i < 6; i++) ...[...thump(60), ..._silence(0.12), ...thump(55), ..._silence(0.55)]];
}

List<double> _staticNoise() {
  final rnd = math.Random(4);
  return [for (var i = 0; i < _n(3); i++) 0.35 * (rnd.nextDouble() * 2 - 1)];
}

List<double> _spooky() {
  final n = _n(4);
  var phase = 0.0;
  return [
    for (var i = 0; i < n; i++)
      () {
        final t = i / _rate;
        final f = 440 + 120 * math.sin(2 * math.pi * 0.5 * t) + 12 * math.sin(2 * math.pi * 6 * t);
        phase += 2 * math.pi * f / _rate;
        return 0.35 * math.sin(phase) * math.min(1.0, t);
      }(),
  ];
}

List<double> _tick() => [for (var i = 0; i < 8; i++) ...[..._tone(2500, 0.02, vol: 0.8), ..._silence(0.48)]];
List<double> _censor() => _tone(1000, 0.9, vol: 0.5);
List<double> _gameOver() => [
      ..._square(784, 0.18),
      ..._square(659, 0.18),
      ..._square(523, 0.18),
      ..._square(392, 0.5),
    ];
List<double> _coin() => [..._square(988, 0.08), ..._square(1319, 0.35)];
List<double> _powerUp() => [for (var i = 0; i < 10; i++) ..._square(400 + i * 90.0, 0.05)];
List<double> _explosion() {
  final rnd = math.Random(9);
  final n = _n(2);
  var lp = 0.0;
  return [
    for (var i = 0; i < n; i++)
      () {
        final t = i / _rate;
        lp += (0.05 + 0.3 * math.exp(-t * 3)) * ((rnd.nextDouble() * 2 - 1) - lp);
        return 1.6 * lp * math.exp(-t * 1.8);
      }(),
  ];
}

List<double> _applause() {
  final rnd = math.Random(15);
  final n = _n(3);
  return [
    for (var i = 0; i < n; i++)
      () {
        final t = i / _rate;
        final clap = math.exp(-((t * 23) % 1.0) * 14) * (0.6 + 0.4 * rnd.nextDouble());
        return 0.5 * clap * (rnd.nextDouble() * 2 - 1);
      }(),
  ];
}

List<double> _horn() => [..._square(220, 0.4, vol: 0.4), ..._silence(0.1), ..._square(220, 0.9, vol: 0.4)];
List<double> _drip() => [for (var i = 0; i < 5; i++) ...[..._sweep(900, 1600, 0.06, vol: 0.5), ..._silence(0.5)]];
List<double> _snore() {
  final n = _n(4);
  final rnd = math.Random(2);
  var lp = 0.0;
  return [
    for (var i = 0; i < n; i++)
      () {
        final t = i / _rate;
        final breath = math.max(0.0, math.sin(2 * math.pi * 0.5 * t));
        lp += 0.06 * ((rnd.nextDouble() * 2 - 1) - lp);
        return breath * (0.4 * math.sin(2 * math.pi * 70 * t) * (0.5 + 0.5 * math.sin(2 * math.pi * 35 * t)) + lp * 2);
      }(),
  ];
}

const List<SoundFx> fartFx = [
  SoundFx('💨', 'Пук короткий', _fartShort),
  SoundFx('💨', 'Пук длинный', _fartLong),
  SoundFx('💩', 'Мокрый пук', _fartWet),
  SoundFx('🐭', 'Пук-пищалка', _fartSqueak),
  SoundFx('⛈️', 'Пук-гром', _fartThunder),
  SoundFx('3️⃣', 'Тройной пук', _fartTriple),
  SoundFx('🔫', 'Пук-пулемёт', _fartMachineGun),
  SoundFx('🐢', 'Медленный пук', _fartSlow),
  SoundFx('🎈', 'Сдувшийся шарик', _balloon),
  SoundFx('🤢', 'Отрыжка', _burp),
];

const List<SoundFx> soundFx = [
  SoundFx('🚨', 'Сирена', _siren),
  SoundFx('🚓', 'Полиция', _police),
  SoundFx('🚑', 'Скорая', _ambulance),
  SoundFx('🔥', 'Пожарная тревога', _smokeAlarm),
  SoundFx('🔔', 'Звонок в дверь', _doorbell),
  SoundFx('🚪', 'Стук в дверь', _knock),
  SoundFx('☎️', 'Телефон звонит', _phone),
  SoundFx('⏰', 'Будильник', _alarm),
  SoundFx('🐦', 'Кукушка', _cuckoo),
  SoundFx('🦟', 'Комар', _mosquito),
  SoundFx('🔫', 'Лазер пиу-пиу', _laser),
  SoundFx('🛸', 'НЛО', _ufo),
  SoundFx('🤖', 'Робот', _robot),
  SoundFx('🎺', 'Фанфары', _fanfare),
  SoundFx('😢', 'Провал', _fail),
  SoundFx('🥁', 'Барабанная дробь', _drumroll),
  SoundFx('👏', 'Аплодисменты', _applause),
  SoundFx('💥', 'Взрыв', _explosion),
  SoundFx('🎮', 'Игра окончена', _gameOver),
  SoundFx('🪙', 'Монетка', _coin),
  SoundFx('⭐', 'Бонус', _powerUp),
  SoundFx('🦘', 'Боинг', _boing),
  SoundFx('⬆️', 'Свисток вверх', _slideUp),
  SoundFx('⬇️', 'Свисток вниз', _slideDown),
  SoundFx('❤️', 'Сердцебиение', _heartbeat),
  SoundFx('📺', 'Шум помех', _staticNoise, room: false),
  SoundFx('👻', 'Страшный звук', _spooky),
  SoundFx('🕰️', 'Тиканье часов', _tick),
  SoundFx('🤬', 'Пииип (цензура)', _censor, room: false),
  SoundFx('📯', 'Гудок', _horn),
  SoundFx('💧', 'Капли', _drip),
  SoundFx('😴', 'Храп', _snore),
];
