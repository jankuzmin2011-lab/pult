// Приколы с пультом: призрак, дискотека, горки громкости, таймер сна и др.
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../drivers/driver.dart';
import '../drivers/ir_driver.dart';

class FunTrick {
  final String emoji;
  final String title;
  final String about;
  final bool Function(FunRunner r) available;
  final Future<void> Function(FunRunner r) body;
  const FunTrick(this.emoji, this.title, this.about, this.available, this.body);
}

class FunRunner {
  FunRunner(this.driver);

  final RemoteDriver driver;
  final ValueNotifier<String?> running = ValueNotifier<String?>(null);
  final ValueNotifier<DateTime?> sleepAt = ValueNotifier<DateTime?>(null);
  final Random rnd = Random();
  int _run = 0;
  Timer? _sleepTimer;

  bool has(RKey k) => driver.supported.contains(k);

  bool get isProjector => driver.device.isProjector;

  // Состояние экрана во время прикола. У ИК-пульта кнопки «стоп-кадр», «чёрный экран» и
  // «без звука» — переключатели, поэтому помним, что включено, и в конце всё возвращаем.
  bool _frozen = false;
  bool _hidden = false;
  bool _muted = false;
  Future<void>? _restoring;

  bool get frozen => _frozen;
  bool get hidden => _hidden;

  bool get _toggleOnly => driver is IrDriver;

  Future<void> press(RKey k) async {
    switch (k) {
      case RKey.freezeOn:
        if (_toggleOnly && _frozen) return;
        _frozen = true;
      case RKey.freezeOff:
        if (_toggleOnly && !_frozen) return;
        _frozen = false;
      case RKey.freeze:
        _frozen = !_frozen;
      case RKey.picMuteOn:
      case RKey.blackScreen:
        if (_toggleOnly && _hidden) return;
        _hidden = true;
      case RKey.picMuteOff:
        if (_toggleOnly && !_hidden) return;
        _hidden = false;
      case RKey.blank:
        _hidden = !_hidden;
      case RKey.mute:
        _muted = !_muted;
      case RKey.soundMuteOn:
        _muted = true;
      case RKey.soundMuteOff:
        _muted = false;
      default:
        break;
    }
    try {
      await driver.send(k);
    } catch (_) {}
  }

  /// Вернуть экран и звук как были (после прикола или по «Стоп»).
  Future<void> restore() async {
    if (_frozen) {
      _frozen = false;
      try {
        await driver.send(_toggleOnly ? RKey.freeze : RKey.freezeOff);
      } catch (_) {}
    }
    if (_hidden) {
      _hidden = false;
      try {
        await driver.send(_toggleOnly ? RKey.blank : RKey.picMuteOff);
      } catch (_) {}
    }
    if (_muted) {
      _muted = false;
      try {
        await driver.send(_toggleOnly || !has(RKey.soundMuteOff) ? RKey.mute : RKey.soundMuteOff);
      } catch (_) {}
    }
  }

  /// Пауза; false — если прикол остановили. Без постоянного опроса — бережёт батарею.
  Future<bool> pause(int ms, int token) async {
    if (token != _run) return false;
    final c = Completer<bool>();
    final timer = Timer(Duration(milliseconds: ms), () {
      if (!c.isCompleted) c.complete(true);
    });
    final w = (c, timer);
    _waiters.add(w);
    final ok = await c.future;
    _waiters.remove(w);
    return ok && token == _run;
  }

  final Set<(Completer<bool>, Timer)> _waiters = <(Completer<bool>, Timer)>{};

  int _token = 0;
  int get token => _token;

  Future<void> start(FunTrick t) async {
    stop();
    await _restoring;
    final my = ++_run;
    _token = my;
    running.value = t.title;
    onStart?.call(t);
    try {
      await t.body(this);
    } catch (_) {}
    if (_run == my) {
      running.value = null;
      await restore();
    }
  }

  /// Вызывается при запуске прикола (для истории).
  void Function(FunTrick t)? onStart;

  void stop() {
    _run++;
    running.value = null;
    _restoring = restore();
    for (final w in _waiters.toList()) {
      w.$2.cancel();
      if (!w.$1.isCompleted) w.$1.complete(false);
    }
    _waiters.clear();
  }

  void setSleep(int minutes) {
    _sleepTimer?.cancel();
    final at = DateTime.now().add(Duration(minutes: minutes));
    sleepAt.value = at;
    _sleepTimer = Timer(Duration(minutes: minutes), () async {
      sleepAt.value = null;
      if (has(RKey.powerOff)) {
        await press(RKey.powerOff);
      } else {
        await press(RKey.power);
      }
    });
  }

  void cancelSleep() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    sleepAt.value = null;
  }

  void dispose() {
    stop();
    cancelSleep();
  }
}

// ---------- Помощники ----------

typedef _Body = Future<void> Function(FunRunner r);

/// Скрыть экран (лучший способ для этого устройства).
Future<void> _hideOn(FunRunner r) async {
  if (r.has(RKey.blackScreen)) {
    await r.press(RKey.blackScreen);
  } else if (r.has(RKey.picMuteOn)) {
    await r.press(RKey.picMuteOn);
  } else if (r.has(RKey.blank)) {
    await r.press(RKey.blank);
  }
}

Future<void> _hideOff(FunRunner r) async {
  if (r.has(RKey.picMuteOff)) {
    await r.press(RKey.picMuteOff);
  } else if (r.has(RKey.blank)) {
    await r.press(RKey.blank);
  }
}

bool _canHide(FunRunner r) => r.has(RKey.picMuteOn) || r.has(RKey.blank) || r.has(RKey.blackScreen);

bool _canFreeze(FunRunner r) => r.has(RKey.freezeOn) && r.has(RKey.freezeOff);

/// Повторить действие n раз с паузой; false — если остановили.
Future<bool> _repeat(FunRunner r, int n, int ms, Future<void> Function(int i) f) async {
  final t = r.token;
  for (var i = 0; i < n; i++) {
    await f(i);
    if (!await r.pause(ms, t)) return false;
  }
  return true;
}

// ---------- Приколы для проектора ----------

Future<void> _freezeTrap(FunRunner r) async {
  await r.press(RKey.freezeOn);
  await r.pause(30000, r.token);
  await r.press(RKey.freezeOff);
}

Future<void> _freezeLong(FunRunner r) async {
  await r.press(RKey.freezeOn);
  await r.pause(120000, r.token);
  await r.press(RKey.freezeOff);
}

Future<void> _mirage(FunRunner r) async {
  await _repeat(r, 10, 600, (i) => r.press(i.isEven ? RKey.freezeOn : RKey.freezeOff));
  await r.press(RKey.freezeOff);
}

Future<void> _freezeBlink(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 6; i++) {
    await r.press(RKey.freezeOn);
    if (!await r.pause(4000, t)) break;
    await r.press(RKey.freezeOff);
    if (!await r.pause(2000, t)) break;
  }
  await r.press(RKey.freezeOff);
}

Future<void> _upsideDown(FunRunner r) async {
  await r.press(RKey.flipOn);
  await r.pause(20000, r.token);
  await r.press(RKey.flipOff);
}

Future<void> _mirror(FunRunner r) async {
  await r.press(RKey.mirror);
  await r.pause(20000, r.token);
  await r.press(RKey.mirror);
}

Future<void> _tumble(FunRunner r) async {
  final t = r.token;
  final steps = [RKey.mirror, RKey.ceiling, RKey.mirror, RKey.ceiling];
  for (final k in steps) {
    await r.press(k);
    if (!await r.pause(2500, t)) break;
  }
}

Future<void> _carousel(FunRunner r) async {
  var count = 0;
  await _repeat(r, 10, 1200, (i) async {
    await r.press(RKey.mirror);
    count++;
  });
  if (count.isOdd) await r.press(RKey.mirror);
}

Future<void> _blueScreen(FunRunner r) async {
  await r.press(RKey.blueScreen);
  await r.pause(10000, r.token);
  await r.press(RKey.picMuteOff);
}

Future<void> _logoScreen(FunRunner r) async {
  await r.press(RKey.logoScreen);
  await r.pause(10000, r.token);
  await r.press(RKey.picMuteOff);
}

Future<void> _fakeOff(FunRunner r) async {
  await _hideOn(r);
  if (r.has(RKey.soundMuteOn)) await r.press(RKey.soundMuteOn);
  await r.pause(15000, r.token);
  await _hideOff(r);
  if (r.has(RKey.soundMuteOff)) await r.press(RKey.soundMuteOff);
}

Future<void> _hide(FunRunner r) async {
  if (_canHide(r)) {
    await _hideOn(r);
    await r.pause(6000, r.token);
    await _hideOff(r);
  } else {
    await r.press(RKey.mute);
    await r.pause(8000, r.token);
    await r.press(RKey.mute);
  }
}

Future<void> _disco(FunRunner r) async {
  final t = r.token;
  if (_canHide(r)) {
    for (var i = 0; i < 6; i++) {
      await _hideOn(r);
      final ok = await r.pause(700, t);
      await _hideOff(r);
      if (!ok || !await r.pause(700, t)) return;
    }
  } else if (r.has(RKey.mute)) {
    for (var i = 0; i < 6; i++) {
      await r.press(RKey.mute);
      final ok = await r.pause(600, t);
      await r.press(RKey.mute);
      if (!ok || !await r.pause(600, t)) return;
    }
  }
}

Future<void> _strobe(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 15; i++) {
    await _hideOn(r);
    final ok = await r.pause(250, t);
    await _hideOff(r);
    if (!ok || !await r.pause(250, t)) return;
  }
}

Future<void> _sos(FunRunner r) async {
  final t = r.token;
  const pattern = [1, 1, 1, 3, 3, 3, 1, 1, 1];
  for (final p in pattern) {
    await _hideOn(r);
    final ok = await r.pause(p * 350, t);
    await _hideOff(r);
    if (!ok || !await r.pause(350, t)) return;
  }
}

Future<void> _trafficLight(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 5; i++) {
    await r.press(RKey.blackScreen);
    if (!await r.pause(1000, t)) break;
    await r.press(RKey.blueScreen);
    if (!await r.pause(1000, t)) break;
    await r.press(RKey.picMuteOff);
    if (!await r.pause(1000, t)) break;
  }
  await r.press(RKey.picMuteOff);
}

Future<void> _colorMusic(FunRunner r) => _repeat(r, 12, 1300, (_) => r.press(RKey.colorMode));

Future<void> _brightPulse(FunRunner r) async {
  var n = 0;
  await _repeat(r, 10, 2200, (_) async {
    await r.press(RKey.ecoToggle);
    n++;
  });
  if (n.isOdd) await r.press(RKey.ecoToggle);
}

Future<void> _aspectDance(FunRunner r) => _repeat(r, 8, 1800, (_) => r.press(RKey.aspect));

Future<void> _sourceRoulette(FunRunner r) async {
  await _repeat(r, 5, 4500, (_) => r.press(RKey.nextSource));
  await r.press(RKey.sourceRestore);
}

Future<void> _inputSwap(FunRunner r) async {
  await r.press(RKey.input);
  await r.pause(5000, r.token);
  await r.press(RKey.input);
}

Future<void> _zoomPulse(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 4; i++) {
    for (var k = 0; k < 3; k++) {
      await r.press(RKey.zoomIn);
    }
    if (!await r.pause(1500, t)) break;
    for (var k = 0; k < 3; k++) {
      await r.press(RKey.zoomOut);
    }
    if (!await r.pause(1500, t)) break;
  }
}

Future<void> _blur(FunRunner r) async {
  for (var k = 0; k < 4; k++) {
    await r.press(RKey.focusOut);
  }
  await r.pause(10000, r.token);
  for (var k = 0; k < 4; k++) {
    await r.press(RKey.focusIn);
  }
}

Future<void> _keystone(FunRunner r) async {
  for (var k = 0; k < 6; k++) {
    await r.press(RKey.keystoneUp);
  }
  await r.pause(10000, r.token);
  for (var k = 0; k < 6; k++) {
    await r.press(RKey.keystoneDown);
  }
}

Future<void> _autoSpam(FunRunner r) => _repeat(r, 3, 4000, (_) => r.press(RKey.autoAdjust));

Future<void> _projGhost(FunRunner r) async {
  final t = r.token;
  final acts = <_Body>[
    if (_canFreeze(r)) (r) async {
      await r.press(RKey.freezeOn);
      await r.pause(4000, t);
      await r.press(RKey.freezeOff);
    },
    if (_canHide(r)) (r) async {
      await _hideOn(r);
      await r.pause(1500, t);
      await _hideOff(r);
    },
    if (r.has(RKey.mirror)) (r) async {
      await r.press(RKey.mirror);
      await r.pause(3000, t);
      await r.press(RKey.mirror);
    },
    if (r.has(RKey.colorMode)) (r) => r.press(RKey.colorMode),
    if (r.has(RKey.volUp)) (r) => r.press(RKey.volUp),
  ];
  if (acts.isEmpty) return;
  while (await r.pause(5000 + r.rnd.nextInt(15000), t)) {
    await acts[r.rnd.nextInt(acts.length)](r);
  }
}

// ---------- Приколы для телевизора (и звука проектора) ----------

Future<void> _ghost(FunRunner r) async {
  final t = r.token;
  final actions = <Future<void> Function()>[];
  if (r.has(RKey.volUp) && r.has(RKey.volDown)) {
    actions.add(() async {
      await r.press(RKey.volUp);
      await r.press(RKey.volUp);
    });
    actions.add(() async {
      await r.press(RKey.volDown);
      await r.press(RKey.volDown);
    });
  }
  if (r.has(RKey.chUp)) actions.add(() => r.press(RKey.chUp));
  if (r.has(RKey.chDown)) actions.add(() => r.press(RKey.chDown));
  if (r.has(RKey.mute)) {
    actions.add(() async {
      await r.press(RKey.mute);
      if (await r.pause(3000, t)) await r.press(RKey.mute);
    });
  }
  if (actions.isEmpty) return;
  while (await r.pause(4000 + r.rnd.nextInt(11000), t)) {
    await actions[r.rnd.nextInt(actions.length)]();
  }
}

Future<void> _volumeCoaster(FunRunner r) async {
  final t = r.token;
  for (var round = 0; round < 3; round++) {
    for (var i = 0; i < 10; i++) {
      await r.press(RKey.volUp);
      if (!await r.pause(70, t)) return;
    }
    for (var i = 0; i < 10; i++) {
      await r.press(RKey.volDown);
      if (!await r.pause(70, t)) return;
    }
  }
}

Future<void> _volumeRocket(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 15; i++) {
    await r.press(RKey.volUp);
    if (!await r.pause(40, t)) return;
  }
  await r.pause(2000, t);
  for (var i = 0; i < 15; i++) {
    await r.press(RKey.volDown);
    if (!await r.pause(40, t)) return;
  }
}

Future<void> _stickyVolume(FunRunner r) => _repeat(r, 10, 3000, (_) => r.press(RKey.volUp));

Future<void> _slowQuiet(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 10; i++) {
    if (!await r.pause(20000, t)) return;
    await r.press(RKey.volDown);
  }
}

Future<void> _silence(FunRunner r) async {
  final on = r.has(RKey.soundMuteOn) ? RKey.soundMuteOn : RKey.mute;
  final off = r.has(RKey.soundMuteOff) ? RKey.soundMuteOff : RKey.mute;
  await r.press(on);
  await r.pause(10000, r.token);
  await r.press(off);
}

Future<void> _channelSurf(FunRunner r) => _repeat(r, 12, 1100, (_) => r.press(RKey.chUp));

Future<void> _channelPingPong(FunRunner r) => _repeat(r, 10, 800, (i) => r.press(i.isEven ? RKey.chUp : RKey.chDown));

Future<void> _randomChannel(FunRunner r) async {
  await _repeat(r, 6, 5000, (_) async {
    final n = 1 + r.rnd.nextInt(30);
    for (final d in '$n'.split('')) {
      await r.press(numberKeys[int.parse(d)]);
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  });
}

Future<void> _pauseTrap(FunRunner r) async {
  final t = r.token;
  final pause = r.has(RKey.pause) ? RKey.pause : RKey.playPause;
  final play = r.has(RKey.play) ? RKey.play : RKey.playPause;
  for (var i = 0; i < 6; i++) {
    if (!await r.pause(8000, t)) return;
    await r.press(pause);
    if (!await r.pause(2000, t)) {
      await r.press(play);
      return;
    }
    await r.press(play);
  }
}

Future<void> _rewindJoke(FunRunner r) async {
  await _repeat(r, 3, 700, (_) => r.press(RKey.rewind));
  if (r.has(RKey.play)) await r.press(RKey.play);
}

Future<void> _homeHome(FunRunner r) => _repeat(r, 4, 15000, (_) => r.press(RKey.home));

Future<void> _menuDance(FunRunner r) async {
  final t = r.token;
  await r.press(RKey.menu);
  for (var i = 0; i < 8; i++) {
    if (!await r.pause(600, t)) break;
    await r.press(i.isEven ? RKey.down : RKey.right);
  }
  await r.pause(800, t);
  await r.press(RKey.back);
  await r.pause(500, t);
  await r.press(RKey.back);
}

Future<void> _jitter(FunRunner r) async {
  const keys = [RKey.up, RKey.down, RKey.left, RKey.right];
  await _repeat(r, 20, 250, (_) => r.press(keys[r.rnd.nextInt(4)]));
}

Future<void> _crazyRemote(FunRunner r) async {
  final safe = [
    RKey.volUp, RKey.volDown, RKey.chUp, RKey.chDown, RKey.up, RKey.down, RKey.left, RKey.right,
  ].where(r.has).toList();
  if (safe.isEmpty) return;
  await _repeat(r, 15, 1000, (_) => r.press(safe[r.rnd.nextInt(safe.length)]));
}

Future<void> _blink(FunRunner r) async {
  // Выключить и сразу включить обратно
  await r.press(RKey.power);
  await r.pause(4000, r.token);
  await r.press(RKey.power);
}

// ---------- Ещё приколы для проектора (смешнее) ----------

Future<void> _sneeze(FunRunner r) async {
  final t = r.token;
  for (var k = 0; k < 3; k++) {
    for (var i = 0; i < 3; i++) {
      await _hideOn(r);
      if (!await r.pause(120, t)) return _hideOff(r);
      await _hideOff(r);
      if (!await r.pause(150, t)) return;
    }
    await _hideOn(r);
    await r.pause(1200, t);
    await _hideOff(r);
    if (!await r.pause(4000, t)) return;
  }
}

Future<void> _fallAsleep(FunRunner r) async {
  final t = r.token;
  if (r.has(RKey.ecoToggle)) await r.press(RKey.ecoToggle);
  if (!await r.pause(4000, t)) return;
  if (_canFreeze(r)) await r.press(RKey.freezeOn);
  if (!await r.pause(4000, t)) return;
  await _hideOn(r);
  await r.pause(10000, t);
  await _hideOff(r);
  if (_canFreeze(r)) await r.press(RKey.freezeOff);
  if (r.has(RKey.ecoToggle)) await r.press(RKey.ecoToggle);
}

Future<void> _drunk(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 6; i++) {
    final up = i.isEven;
    for (var k = 0; k < 3; k++) {
      await r.press(up ? RKey.keystoneUp : RKey.keystoneDown);
    }
    if (!await r.pause(900, t)) break;
  }
  if (r.has(RKey.mirror)) {
    await r.press(RKey.mirror);
    await r.pause(3000, t);
    await r.press(RKey.mirror);
  }
}

Future<void> _heartbeatScreen(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 8; i++) {
    await _hideOn(r);
    await r.pause(120, t);
    await _hideOff(r);
    await r.pause(150, t);
    await _hideOn(r);
    await r.pause(120, t);
    await _hideOff(r);
    if (!await r.pause(900, t)) return;
  }
}

Future<void> _seaSick(FunRunner r) async {
  final t = r.token;
  for (var w = 0; w < 3; w++) {
    for (var k = 0; k < 3; k++) {
      await r.press(RKey.keystoneUp);
      if (!await r.pause(300, t)) return;
    }
    for (var k = 0; k < 6; k++) {
      await r.press(RKey.keystoneDown);
      if (!await r.pause(300, t)) return;
    }
    for (var k = 0; k < 3; k++) {
      await r.press(RKey.keystoneUp);
      if (!await r.pause(300, t)) return;
    }
  }
}

Future<void> _chameleon(FunRunner r) async {
  await _repeat(r, 10, 1500, (i) => r.press(i.isEven ? RKey.colorMode : RKey.aspect));
}

Future<void> _oldTape(FunRunner r) async {
  await _repeat(r, 16, 300, (i) => r.press(i.isEven ? RKey.freezeOn : RKey.freezeOff));
  await r.press(RKey.freezeOff);
}

Future<void> _laggy(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 15; i++) {
    await r.press(RKey.freezeOn);
    if (!await r.pause(1000, t)) break;
    await r.press(RKey.freezeOff);
    if (!await r.pause(300, t)) break;
  }
  await r.press(RKey.freezeOff);
}

Future<void> _thunder(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 4; i++) {
    for (var k = 0; k < 2; k++) {
      await _hideOn(r);
      await r.pause(90, t);
      await _hideOff(r);
      await r.pause(120, t);
    }
    await _hideOn(r);
    final ok = await r.pause(2500, t);
    await _hideOff(r);
    if (!ok || !await r.pause(3000, t)) return;
  }
}

Future<void> _helicopter(FunRunner r) async {
  final steps = [RKey.mirror, RKey.ceiling, RKey.mirror, RKey.ceiling];
  final t = r.token;
  for (var i = 0; i < 12; i++) {
    await r.press(steps[i % 4]);
    if (!await r.pause(600, t)) break;
  }
}

Future<void> _compass(FunRunner r) async {
  var n = 0;
  await _repeat(r, 6, 1500, (_) async {
    await r.press(RKey.ceiling);
    n++;
  });
  if (n.isOdd) await r.press(RKey.ceiling);
}

Future<void> _peekaboo(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 8; i++) {
    await _hideOn(r);
    if (!await r.pause(2000, t)) return _hideOff(r);
    await _hideOff(r);
    if (!await r.pause(400, t)) return;
  }
}

Future<void> _closeEyes(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 5; i++) {
    await _hideOn(r);
    if (!await r.pause(3000, t)) return _hideOff(r);
    await _hideOff(r);
    if (!await r.pause(1000, t)) return;
  }
}

Future<void> _dayNight(FunRunner r) async {
  var n = 0;
  await _repeat(r, 6, 4000, (_) async {
    await r.press(RKey.ecoToggle);
    n++;
  });
  if (n.isOdd) await r.press(RKey.ecoToggle);
}

Future<void> _signalLost(FunRunner r) async {
  await r.press(RKey.nextSource);
  await r.pause(8000, r.token);
  await r.press(RKey.sourceRestore);
}

Future<void> _jackpot(FunRunner r) async {
  await _repeat(r, 8, 1300, (_) => r.press(RKey.nextSource));
  await r.press(RKey.sourceRestore);
}

Future<void> _iceAge(FunRunner r) async {
  await r.press(RKey.freezeOn);
  await r.pause(300000, r.token);
  await r.press(RKey.freezeOff);
}

Future<void> _silentMovie(FunRunner r) async {
  final on = r.has(RKey.soundMuteOn) ? RKey.soundMuteOn : RKey.mute;
  final off = r.has(RKey.soundMuteOff) ? RKey.soundMuteOff : RKey.mute;
  await r.press(on);
  await r.pause(60000, r.token);
  await r.press(off);
}

Future<void> _eclipse(FunRunner r) async {
  await _hideOn(r);
  await r.pause(30000, r.token);
  await _hideOff(r);
}

Future<void> _blueDeath(FunRunner r) async {
  await r.press(RKey.blueScreen);
  await r.pause(30000, r.token);
  await r.press(RKey.picMuteOff);
}

Future<void> _cliffhanger(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 5; i++) {
    if (!await r.pause(30000, t)) return;
    await r.press(RKey.freezeOn);
    final ok = await r.pause(10000, t);
    await r.press(RKey.freezeOff);
    if (!ok) return;
  }
}

Future<void> _beethoven(FunRunner r) async {
  final t = r.token;
  for (var k = 0; k < 3; k++) {
    for (final d in const [250, 250, 250, 1200]) {
      await _hideOn(r);
      final ok = await r.pause(d, t);
      await _hideOff(r);
      if (!ok || !await r.pause(200, t)) return;
    }
    if (!await r.pause(1500, t)) return;
  }
}

Future<void> _firework(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 5; i++) {
    await r.press(RKey.colorMode);
    if (!await r.pause(400, t)) return;
  }
  for (var i = 0; i < 8; i++) {
    await _hideOn(r);
    await r.pause(150, t);
    await _hideOff(r);
    if (!await r.pause(150, t)) return;
  }
}

Future<void> _poltergeist(FunRunner r) async {
  final t = r.token;
  final acts = <_Body>[
    if (_canFreeze(r)) (r) async {
      await r.press(RKey.freezeOn);
      await r.pause(2500, t);
      await r.press(RKey.freezeOff);
    },
    if (_canHide(r)) (r) async {
      await _hideOn(r);
      await r.pause(700, t);
      await _hideOff(r);
    },
    if (r.has(RKey.mirror)) (r) async {
      await r.press(RKey.mirror);
      await r.pause(1500, t);
      await r.press(RKey.mirror);
    },
    if (r.has(RKey.ceiling)) (r) async {
      await r.press(RKey.ceiling);
      await r.pause(1500, t);
      await r.press(RKey.ceiling);
    },
    if (r.has(RKey.colorMode)) (r) => r.press(RKey.colorMode),
    if (r.has(RKey.blueScreen)) (r) async {
      await r.press(RKey.blueScreen);
      await r.pause(800, t);
      await r.press(RKey.picMuteOff);
    },
  ];
  if (acts.isEmpty) return;
  while (await r.pause(2000 + r.rnd.nextInt(4000), t)) {
    await acts[r.rnd.nextInt(acts.length)](r);
  }
}

Future<void> _fakeReboot(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 4; i++) {
    await r.press(RKey.blackScreen);
    if (!await r.pause(3000, t)) break;
    await r.press(r.has(RKey.logoScreen) ? RKey.logoScreen : RKey.blueScreen);
    if (!await r.pause(3000, t)) break;
    await r.press(RKey.picMuteOff);
    if (!await r.pause(3000, t)) break;
  }
  await r.press(RKey.picMuteOff);
}

Future<void> _loudLesson(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 10; i++) {
    await r.press(RKey.volUp);
    if (!await r.pause(150, t)) return;
  }
  await r.pause(8000, t);
  for (var i = 0; i < 10; i++) {
    await r.press(RKey.volDown);
    if (!await r.pause(150, t)) return;
  }
}

Future<void> _zoomBreath(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 6; i++) {
    await r.press(RKey.zoomIn);
    if (!await r.pause(800, t)) return;
    await r.press(RKey.zoomOut);
    if (!await r.pause(800, t)) return;
  }
}

Future<void> _wink(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 3; i++) {
    await r.press(RKey.mirror);
    await r.pause(300, t);
    await r.press(RKey.mirror);
    if (!await r.pause(2500, t)) return;
  }
}


// ---------- Новые приколы для проектора (работают и через ИК) ----------

/// Вирус: 20 секунд проектор «глючит» — стоп-кадры и вспышки в случайном порядке.
Future<void> _virus(FunRunner r) async {
  final t = r.token;
  final end = DateTime.now().add(const Duration(seconds: 20));
  while (DateTime.now().isBefore(end)) {
    final useFreeze = _canFreeze(r) && (!_canHide(r) || r.rnd.nextBool());
    if (useFreeze) {
      await r.press(r.frozen ? RKey.freezeOff : RKey.freezeOn);
    } else {
      await _hideOn(r);
      if (!await r.pause(150 + r.rnd.nextInt(350), t)) return;
      await _hideOff(r);
    }
    if (!await r.pause(400 + r.rnd.nextInt(1100), t)) return;
  }
}

/// Тайный зум: картинка медленно приближается, потом возвращается.
Future<void> _secretZoom(FunRunner r) async {
  final t = r.token;
  var n = 0;
  for (var i = 0; i < 6; i++) {
    await r.press(RKey.zoomIn);
    n++;
    if (!await r.pause(3500, t)) break;
  }
  await r.pause(8000, t);
  for (var i = 0; i < n; i++) {
    await r.press(RKey.zoomOut);
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
}

/// Проектор «сам себя настраивает»: открывает меню и ходит по нему.
Future<void> _selfTune(FunRunner r) async {
  final t = r.token;
  for (var round = 0; round < 2; round++) {
    await r.press(RKey.menu);
    if (!await r.pause(1500, t)) break;
    for (final k in [RKey.down, RKey.down, RKey.right, RKey.down, RKey.left, RKey.up]) {
      if (!r.has(k)) continue;
      await r.press(k);
      if (!await r.pause(700, t)) break;
    }
    if (!await r.pause(800, t)) break;
    await r.press(r.has(RKey.back) ? RKey.back : RKey.menu);
    await r.press(r.has(RKey.back) ? RKey.back : RKey.menu);
    if (!await r.pause(3000, t)) break;
  }
  // на всякий случай закрыть меню
  if (r.has(RKey.back)) {
    await r.press(RKey.back);
    await r.press(RKey.back);
  }
}

/// Помехи: раз в 6–12 секунд короткая «вспышка» темноты, 2 минуты.
Future<void> _interference(FunRunner r) async {
  final t = r.token;
  final end = DateTime.now().add(const Duration(minutes: 2));
  while (DateTime.now().isBefore(end)) {
    if (!await r.pause(6000 + r.rnd.nextInt(6000), t)) return;
    final flashes = 1 + r.rnd.nextInt(2);
    for (var i = 0; i < flashes; i++) {
      await _hideOn(r);
      if (!await r.pause(220, t)) return;
      await _hideOff(r);
      if (!await r.pause(180, t)) return;
    }
  }
}

/// Шпион: изредка экран гаснет на секунду — пока не остановишь.
Future<void> _spy(FunRunner r) async {
  final t = r.token;
  while (true) {
    if (!await r.pause(25000 + r.rnd.nextInt(35000), t)) return;
    await _hideOn(r);
    if (!await r.pause(900, t)) return;
    await _hideOff(r);
  }
}

/// Будильник: резко громче на 10 шагов, потом обратно.
Future<void> _alarm(FunRunner r) async {
  final t = r.token;
  var n = 0;
  for (var i = 0; i < 10; i++) {
    await r.press(RKey.volUp);
    n++;
    if (!await r.pause(120, t)) break;
  }
  await r.pause(4000, t);
  for (var i = 0; i < n; i++) {
    await r.press(RKey.volDown);
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }
}

/// Сюрприз: через 20–60 секунд картинка замирает на 15 секунд.
Future<void> _surprise(FunRunner r) async {
  final t = r.token;
  if (!await r.pause(20000 + r.rnd.nextInt(40000), t)) return;
  await r.press(RKey.freezeOn);
  await r.pause(15000, t);
  await r.press(RKey.freezeOff);
}

/// «Починили… нет»: зависло, ожило на 2 секунды — и снова зависло.
Future<void> _fixedNot(FunRunner r) async {
  final t = r.token;
  await r.press(RKey.freezeOn);
  if (!await r.pause(10000, t)) return;
  await r.press(RKey.freezeOff);
  if (!await r.pause(2000, t)) return;
  await r.press(RKey.freezeOn);
  if (!await r.pause(12000, t)) return;
  await r.press(RKey.freezeOff);
}

/// Проектор умирает: гаснет всё дольше и дольше.
Future<void> _dying(FunRunner r) async {
  final t = r.token;
  for (final ms in [200, 400, 700, 1000, 1500, 2500, 6000]) {
    await _hideOn(r);
    if (!await r.pause(ms, t)) return;
    await _hideOff(r);
    if (!await r.pause(2500, t)) return;
  }
}

/// Мигалка: быстро-быстро-быстро… пауза.
Future<void> _police(FunRunner r) async {
  final t = r.token;
  for (var round = 0; round < 6; round++) {
    for (var i = 0; i < 3; i++) {
      await _hideOn(r);
      if (!await r.pause(120, t)) return;
      await _hideOff(r);
      if (!await r.pause(120, t)) return;
    }
    if (!await r.pause(700, t)) return;
  }
}

/// Тишина в классе: звук пропадает на 20 секунд.
Future<void> _quietClass(FunRunner r) async {
  await r.press(r.has(RKey.soundMuteOn) ? RKey.soundMuteOn : RKey.mute);
  await r.pause(20000, r.token);
  await r.press(r.has(RKey.soundMuteOff) ? RKey.soundMuteOff : RKey.mute);
}

final List<FunTrick> funTricks = [
  // Новые
  FunTrick('🦠', 'Вирус', '20 секунд проектор «глючит»: замирает и мигает', (r) => _canFreeze(r) || _canHide(r), _virus),
  FunTrick('💀', 'Проектор умирает', 'Гаснет всё дольше и дольше', _canHide, _dying),
  FunTrick('🔧', 'Починили… нет', 'Зависло, ожило на 2 секунды — и снова зависло', _canFreeze, _fixedNot),
  FunTrick('🕵️', 'Шпион', 'Изредка экран гаснет на секунду — пока не остановишь', _canHide, _spy),
  FunTrick('🚨', 'Мигалка', 'Экран мигает как полицейская мигалка', _canHide, _police),
  FunTrick('🔎', 'Тайный зум', 'Картинка медленно приближается, потом обратно', (r) => r.has(RKey.zoomIn) && r.has(RKey.zoomOut), _secretZoom),
  FunTrick('🛠️', 'Проектор настраивается', 'Сам открывает меню и ходит по нему', (r) => r.has(RKey.menu) && r.has(RKey.down), _selfTune),
  FunTrick('📺', 'Помехи', 'Короткие вспышки темноты 2 минуты', _canHide, _interference),
  FunTrick('⏰', 'Будильник', 'Резко громко на 4 секунды', (r) => r.has(RKey.volUp) && r.has(RKey.volDown), _alarm),
  FunTrick('🎁', 'Сюрприз', 'Через 20–60 секунд картинка замрёт', _canFreeze, _surprise),
  FunTrick('🤫', 'Тишина в классе', 'Звук пропадает на 20 секунд', (r) => r.has(RKey.mute) || r.has(RKey.soundMuteOn), _quietClass),

  // Проектор
  FunTrick('❄️', 'Ловушка-стоп-кадр', 'Картинка замирает на 30 секунд', _canFreeze, _freezeTrap),
  FunTrick('🧊', 'Мираж', 'Картинка то замирает, то оживает', _canFreeze, _mirage),
  FunTrick('🥶', 'Долгая заморозка', 'Стоп-кадр на 2 минуты — все думают, что зависло', _canFreeze, _freezeLong),
  FunTrick('🎞️', 'Заикание', 'Замирает на 4 секунды, идёт 2 секунды — и так 6 раз', _canFreeze, _freezeBlink),
  FunTrick('🙃', 'Вверх ногами', 'Картинка переворачивается на 20 секунд', (r) => r.has(RKey.flipOn), _upsideDown),
  FunTrick('🪞', 'Зеркало', 'Всё отражается слева направо на 20 секунд', (r) => r.has(RKey.mirror), _mirror),
  FunTrick('🤸', 'Кувырок', 'Картинка крутится: зеркало, вверх ногами, обратно',
      (r) => r.has(RKey.mirror) && r.has(RKey.ceiling), _tumble),
  FunTrick('🌀', 'Карусель', 'Зеркало туда-сюда 10 раз', (r) => r.has(RKey.mirror), _carousel),
  FunTrick('🔵', 'Синий экран', 'Синий экран на 10 секунд', (r) => r.has(RKey.blueScreen), _blueScreen),
  FunTrick('🖼️', 'Заставка вместо урока', 'Логотип проектора на 10 секунд', (r) => r.has(RKey.logoScreen), _logoScreen),
  FunTrick('🚥', 'Светофор', 'Чёрный → синий → картинка, 5 раз',
      (r) => r.has(RKey.blackScreen) && r.has(RKey.blueScreen), _trafficLight),
  FunTrick('⬛', 'Ложное выключение', 'Экран и звук пропадают на 15 секунд', _canHide, _fakeOff),
  FunTrick('🙈', 'Прятки', 'Экран (или звук) пропадает на несколько секунд',
      (r) => _canHide(r) || r.has(RKey.mute), _hide),
  FunTrick('🪩', 'Дискотека', 'Экран мигает', (r) => _canHide(r) || r.has(RKey.mute), _disco),
  FunTrick('⚡', 'Стробоскоп', 'Быстрое мигание экрана', _canHide, _strobe),
  FunTrick('🆘', 'SOS морзянкой', 'Экран мигает «SOS»', _canHide, _sos),
  FunTrick('🎨', 'Цветомузыка', 'Режимы цвета меняются сами', (r) => r.has(RKey.colorMode), _colorMusic),
  FunTrick('🌗', 'Яркость-пульс', 'Проектор то ярче, то темнее', (r) => r.has(RKey.ecoToggle), _brightPulse),
  FunTrick('📐', 'Танец формата', 'Картинка растягивается и сжимается', (r) => r.has(RKey.aspect), _aspectDance),
  FunTrick('🎰', 'Рулетка входов', 'Переключает входы, потом возвращает', (r) => r.has(RKey.nextSource), _sourceRoulette),
  FunTrick('🔁', 'Чужой вход', 'Переключает вход на 5 секунд и обратно', (r) => r.has(RKey.input), _inputSwap),
  FunTrick('🔍', 'Зум-пульс', 'Картинка то больше, то меньше', (r) => r.has(RKey.zoomIn) && r.has(RKey.zoomOut), _zoomPulse),
  FunTrick('🎯', 'Расфокус', 'Картинка мутнеет на 10 секунд (если фокус с мотором)',
      (r) => r.has(RKey.focusIn) && r.has(RKey.focusOut), _blur),
  FunTrick('📏', 'Кривая картинка', 'Трапеция на 10 секунд', (r) => r.has(RKey.keystoneUp) && r.has(RKey.keystoneDown),
      _keystone),
  FunTrick('✨', 'Автонастройка-спам', 'Проектор 3 раза сам «настраивается»', (r) => r.has(RKey.autoAdjust), _autoSpam),
  FunTrick('👻', 'Призрак проектора', 'Случайно замирает, мигает и отражается, пока не остановишь',
      (r) => _canFreeze(r) || _canHide(r) || r.has(RKey.mirror), _projGhost),
  FunTrick('🤧', 'Проектор чихает', '«Апчхи!» — экран дёргается 3 раза и гаснет', _canHide, _sneeze),
  FunTrick('😴', 'Проектор засыпает', 'Темнеет, замирает и «засыпает» на 10 секунд', _canHide, _fallAsleep),
  FunTrick('🥴', 'Пьяный проектор', 'Картинку шатает туда-сюда',
      (r) => r.has(RKey.keystoneUp) && r.has(RKey.keystoneDown), _drunk),
  FunTrick('💓', 'Сердцебиение', 'Экран бьётся как сердце: тук-тук… тук-тук', _canHide, _heartbeatScreen),
  FunTrick('🌊', 'Морская качка', 'Картинка качается как на корабле',
      (r) => r.has(RKey.keystoneUp) && r.has(RKey.keystoneDown), _seaSick),
  FunTrick('🦎', 'Хамелеон', 'Меняет цвет и форму 10 раз', (r) => r.has(RKey.colorMode) && r.has(RKey.aspect), _chameleon),
  FunTrick('📼', 'Старая кассета', 'Картинка дёргается как зажёванная плёнка', _canFreeze, _oldTape),
  FunTrick('🐢', 'Проектор тормозит', 'Видео «лагает»: секунду стоит, чуть-чуть идёт', _canFreeze, _laggy),
  FunTrick('⛈️', 'Гроза', 'Молнии: две вспышки и темнота', _canHide, _thunder),
  FunTrick('🚁', 'Вертолёт', 'Картинка крутится во все стороны 12 раз',
      (r) => r.has(RKey.mirror) && r.has(RKey.ceiling), _helicopter),
  FunTrick('🧭', 'Компас', 'Картинка переворачивается вверх-вниз 6 раз', (r) => r.has(RKey.ceiling), _compass),
  FunTrick('👀', 'Подглядывание', 'Темно… картинка на миг… темно', _canHide, _peekaboo),
  FunTrick('🙈', 'Закрой глаза', 'Экран 3 секунды тёмный, 1 секунду видно', _canHide, _closeEyes),
  FunTrick('🌓', 'День и ночь', 'Медленно то светлее, то темнее', (r) => r.has(RKey.ecoToggle), _dayNight),
  FunTrick('📡', 'Потеря сигнала', 'Проектор сам пишет «Нет сигнала» на 8 секунд', (r) => r.has(RKey.nextSource), _signalLost),
  FunTrick('🎰', 'Джекпот', 'Входы крутятся как в игровом автомате', (r) => r.has(RKey.nextSource), _jackpot),
  FunTrick('🧊', 'Ледниковый период', 'Стоп-кадр на целых 5 минут', _canFreeze, _iceAge),
  FunTrick('🤐', 'Немое кино', 'Картинка идёт, а звука нет целую минуту',
      (r) => r.has(RKey.soundMuteOn) || r.has(RKey.mute), _silentMovie),
  FunTrick('🌑', 'Затмение', 'Экран тёмный 30 секунд', _canHide, _eclipse),
  FunTrick('💙', 'Синий экран смерти', 'Синий экран на 30 секунд', (r) => r.has(RKey.blueScreen), _blueDeath),
  FunTrick('🎬', 'На самом интересном', 'Каждые 30 секунд пауза на 10 секунд', _canFreeze, _cliffhanger),
  FunTrick('🎵', 'Бетховен', 'Экран мигает «та-та-та-ТАМ»', _canHide, _beethoven),
  FunTrick('🎆', 'Салют', 'Цвета меняются и экран сверкает', (r) => r.has(RKey.colorMode) && _canHide(r), _firework),
  FunTrick('😱', 'Полтергейст', 'Очень злой призрак: что-то происходит каждые 2–6 секунд',
      (r) => _canFreeze(r) || _canHide(r) || r.has(RKey.mirror), _poltergeist),
  FunTrick('🔄', 'Вечная перезагрузка', 'Чёрный → заставка → картинка, будто перезагружается',
      (r) => r.has(RKey.blackScreen), _fakeReboot),
  FunTrick('📢', 'Громкий урок', 'Резко громко на 8 секунд, потом обратно',
      (r) => r.has(RKey.volUp) && r.has(RKey.volDown), _loudLesson),
  FunTrick('🫁', 'Проектор дышит', 'Картинка то больше, то меньше',
      (r) => r.has(RKey.zoomIn) && r.has(RKey.zoomOut), _zoomBreath),
  FunTrick('😉', 'Подмигивание', 'Картинка быстро «моргает» зеркалом', (r) => r.has(RKey.mirror), _wink),
  // Звук и телевизор
  FunTrick('🎢', 'Горки громкости', 'Быстро громче-громче… и тише, 3 раза',
      (r) => r.has(RKey.volUp) && r.has(RKey.volDown), _volumeCoaster),
  FunTrick('🚀', 'Ракета громкости', 'Мгновенно на 15 громче, потом обратно',
      (r) => r.has(RKey.volUp) && r.has(RKey.volDown), _volumeRocket),
  FunTrick('🧲', 'Залипшая громкость', 'Каждые 3 секунды становится громче', (r) => r.has(RKey.volUp), _stickyVolume),
  FunTrick('🐌', 'Тихий шпион', 'Каждые 20 секунд потихоньку делает тише', (r) => r.has(RKey.volDown), _slowQuiet),
  FunTrick('🔇', 'Внезапная тишина', 'Звук пропадает на 10 секунд',
      (r) => r.has(RKey.mute) || r.has(RKey.soundMuteOn), _silence),
  FunTrick('👻', 'Призрак ТВ', 'Сам меняет громкость и каналы в случайные моменты',
      (r) => r.has(RKey.volUp) || r.has(RKey.chUp), _ghost),
  FunTrick('📺', 'Сумасшедшие каналы', 'Каналы переключаются сами 12 раз', (r) => r.has(RKey.chUp), _channelSurf),
  FunTrick('🏓', 'Каналы пинг-понг', 'Канал туда-сюда 10 раз', (r) => r.has(RKey.chUp) && r.has(RKey.chDown),
      _channelPingPong),
  FunTrick('🎲', 'Случайный канал', 'Набирает случайные номера каналов', (r) => r.has(RKey.num1), _randomChannel),
  FunTrick('⏸️', 'Пауза-ловушка', 'Видео само ставится на паузу каждые 8 секунд',
      (r) => r.has(RKey.pause) || r.has(RKey.playPause), _pauseTrap),
  FunTrick('⏪', 'Отмотка назад', 'Сам отматывает видео назад', (r) => r.has(RKey.rewind), _rewindJoke),
  FunTrick('🏠', 'Домой-домой', 'Каждые 15 секунд выходит на главный экран', (r) => r.has(RKey.home), _homeHome),
  FunTrick('💃', 'Танец меню', 'Само открывает меню и бегает по нему', (r) => r.has(RKey.menu) && r.has(RKey.down),
      _menuDance),
  FunTrick('🫨', 'Дрожь', 'Стрелки нажимаются сами 20 раз', (r) => r.has(RKey.up) && r.has(RKey.left), _jitter),
  FunTrick('🤪', 'Пульт сошёл с ума', 'Случайные кнопки каждую секунду', (r) => r.has(RKey.volUp) || r.has(RKey.up),
      _crazyRemote),
  FunTrick('😵', 'Моргнуть', 'Выключает и через 4 секунды включает обратно', (r) => r.has(RKey.power) && !r.isProjector, _blink),
];
