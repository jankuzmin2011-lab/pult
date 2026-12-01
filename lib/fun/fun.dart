// Приколы с пультом: призрак, дискотека, горки громкости, таймер сна и др.
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../drivers/driver.dart';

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

  Future<void> press(RKey k) async {
    try {
      await driver.send(k);
    } catch (_) {}
  }

  /// Пауза; false — если прикол остановили.
  Future<bool> pause(int ms, int token) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      if (token != _run) return false;
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    return token == _run;
  }

  int _token = 0;
  int get token => _token;

  Future<void> start(FunTrick t) async {
    stop();
    final my = ++_run;
    _token = my;
    running.value = t.title;
    try {
      await t.body(this);
    } catch (_) {}
    if (_run == my) running.value = null;
  }

  void stop() {
    _run++;
    running.value = null;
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

// ---------- Сами приколы ----------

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
  if (r.has(RKey.freezeOn) && r.has(RKey.freezeOff)) {
    actions.add(() async {
      await r.press(RKey.freezeOn);
      await r.pause(5000, t);
      await r.press(RKey.freezeOff);
    });
  }
  if (r.has(RKey.picMuteOn) && r.has(RKey.picMuteOff)) {
    actions.add(() async {
      await r.press(RKey.picMuteOn);
      await r.pause(2500, t);
      await r.press(RKey.picMuteOff);
    });
  }
  if (actions.isEmpty) return;
  while (await r.pause(4000 + r.rnd.nextInt(11000), t)) {
    await actions[r.rnd.nextInt(actions.length)]();
  }
}

Future<void> _volumeCoaster(FunRunner r) async {
  final t = r.token;
  for (var round = 0; round < 2; round++) {
    for (var i = 0; i < 8; i++) {
      await r.press(RKey.volUp);
      if (!await r.pause(250, t)) return;
    }
    for (var i = 0; i < 8; i++) {
      await r.press(RKey.volDown);
      if (!await r.pause(250, t)) return;
    }
  }
}

Future<void> _channelSurf(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 12; i++) {
    await r.press(RKey.chUp);
    if (!await r.pause(1300, t)) return;
  }
}

Future<void> _disco(FunRunner r) async {
  final t = r.token;
  if (r.has(RKey.picMuteOn) && r.has(RKey.picMuteOff)) {
    for (var i = 0; i < 6; i++) {
      await r.press(RKey.picMuteOn);
      final ok = await r.pause(700, t);
      await r.press(RKey.picMuteOff);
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

Future<void> _freezeTrap(FunRunner r) async {
  await r.press(RKey.freezeOn);
  await r.pause(30000, r.token);
  await r.press(RKey.freezeOff);
}

Future<void> _hide(FunRunner r) async {
  if (r.has(RKey.picMuteOn) && r.has(RKey.picMuteOff)) {
    await r.press(RKey.picMuteOn);
    await r.pause(6000, r.token);
    await r.press(RKey.picMuteOff);
  } else {
    await r.press(RKey.mute);
    await r.pause(8000, r.token);
    await r.press(RKey.mute);
  }
}

Future<void> _upsideDown(FunRunner r) async {
  await r.press(RKey.flipOn);
  await r.pause(20000, r.token);
  await r.press(RKey.flipOff);
}

Future<void> _blueScreen(FunRunner r) async {
  await r.press(RKey.blueScreen);
  await r.pause(10000, r.token);
  await r.press(RKey.picMuteOff);
}

Future<void> _slowQuiet(FunRunner r) async {
  final t = r.token;
  for (var i = 0; i < 10; i++) {
    if (!await r.pause(20000, t)) return;
    await r.press(RKey.volDown);
  }
}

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

final List<FunTrick> funTricks = [
  FunTrick('👻', 'Призрак', 'Сам меняет громкость и каналы в случайные моменты, пока не остановишь',
      (r) => r.has(RKey.volUp) || r.has(RKey.freezeOn) || r.has(RKey.picMuteOn), _ghost),
  FunTrick('🎢', 'Горки громкости', 'Громче-громче-громче… и тише', (r) => r.has(RKey.volUp) && r.has(RKey.volDown),
      _volumeCoaster),
  FunTrick('📺', 'Сумасшедшие каналы', 'Каналы переключаются сами 12 раз', (r) => r.has(RKey.chUp), _channelSurf),
  FunTrick('🪩', 'Дискотека', 'Экран (или звук) мигает', (r) => r.has(RKey.picMuteOn) || r.has(RKey.mute), _disco),
  FunTrick('❄️', 'Ловушка-стоп-кадр', 'Картинка замирает на 30 секунд',
      (r) => r.has(RKey.freezeOn) && r.has(RKey.freezeOff), _freezeTrap),
  FunTrick('🙈', 'Прятки', 'Экран (или звук) пропадает на несколько секунд',
      (r) => r.has(RKey.picMuteOn) || r.has(RKey.mute), _hide),
  FunTrick('🙃', 'Вверх ногами', 'Картинка переворачивается на 20 секунд (Epson)', (r) => r.has(RKey.flipOn), _upsideDown),
  FunTrick('🔵', 'Синий экран', 'Синий экран на 10 секунд (Epson)', (r) => r.has(RKey.blueScreen), _blueScreen),
  FunTrick('🐌', 'Тихий шпион', 'Каждые 20 секунд потихоньку делает тише', (r) => r.has(RKey.volDown), _slowQuiet),
  FunTrick('💃', 'Танец меню', 'Само открывает меню и бегает по нему', (r) => r.has(RKey.menu) && r.has(RKey.down),
      _menuDance),
];
