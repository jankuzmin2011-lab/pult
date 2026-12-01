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

final List<FunTrick> funTricks = [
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
  FunTrick('😵', 'Моргнуть', 'Выключает и через 4 секунды включает обратно', (r) => r.has(RKey.power), _blink),
];
