// Проекторы NEC / Sharp NEC по сети (порт 7142, двоичные команды NEC).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'driver.dart';

class NecDriver extends RemoteDriver {
  NecDriver(super.device);

  bool _picMute = false;
  bool _soundMute = false;

  // Коды кнопок пульта (команда 050 REMOTE KEY CODE)
  static const Map<RKey, int> _remoteKeys = {
    RKey.power: 0x01,
    RKey.input: 0x04,
    RKey.autoAdjust: 0x05,
    RKey.menu: 0x06,
    RKey.up: 0x07,
    RKey.down: 0x08,
    RKey.right: 0x09,
    RKey.left: 0x0A,
    RKey.ok: 0x0B,
    RKey.back: 0x0C,
    RKey.colorMode: 0x29,
    RKey.freeze: 0x8A,
    RKey.freezeOn: 0x8A,
    RKey.freezeOff: 0x8A,
    RKey.volUp: 0x84,
    RKey.volDown: 0x85,
    RKey.keystoneUp: 0x86,
    RKey.keystoneDown: 0x87,
    RKey.aspect: 0xA3,
  };

  static const Map<RKey, String> _done = {
    RKey.freeze: 'Стоп-кадр вкл/выкл ❄️',
    RKey.freezeOn: 'Стоп-кадр ❄️',
    RKey.freezeOff: 'Стоп-кадр выключен.',
    RKey.volUp: 'Громче 🔊',
    RKey.volDown: 'Тише 🔉',
    RKey.autoAdjust: 'Автонастройка',
    RKey.aspect: 'Формат картинки',
    RKey.colorMode: 'Режим картинки',
  };

  @override
  Set<RKey> get supported => {
        ..._remoteKeys.keys,
        RKey.powerOn,
        RKey.powerOff,
        RKey.blank,
        RKey.picMuteOn,
        RKey.picMuteOff,
        RKey.soundMuteOn,
        RKey.soundMuteOff,
        RKey.allMuteOn,
        RKey.allMuteOff,
        RKey.mute,
        RKey.zoomIn,
        RKey.zoomOut,
        RKey.focusIn,
        RKey.focusOut,
        RKey.hdmi1,
        RKey.hdmi2,
        RKey.pc,
        RKey.video,
        RKey.lan,
        RKey.usb,
      };

  List<int> _withSum(List<int> b) {
    final sum = b.fold<int>(0, (s, v) => s + v) & 0xFF;
    return [...b, sum];
  }

  /// Отправляет команду, true — проектор ответил «успешно».
  Future<bool> _send(List<int> command) async {
    final s = await Socket.connect(device.ip, 7142, timeout: const Duration(seconds: 4));
    final got = <int>[];
    final done = Completer<void>();
    final sub = s.listen((Uint8List d) {
      got.addAll(d);
      if (got.length >= 5 && !done.isCompleted) done.complete();
    }, onDone: () {
      if (!done.isCompleted) done.complete();
    }, onError: (Object _) {
      if (!done.isCompleted) done.complete();
    });
    try {
      s.add(_withSum(command));
      await s.flush();
      await done.future.timeout(const Duration(seconds: 5));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    } finally {
      await sub.cancel();
      s.destroy();
    }
    if (got.isEmpty) throw RemoteError('Проектор не ответил.');
    return (got[0] & 0xF0) == 0x20;
  }

  Future<void> _run(List<int> command, String ok) async {
    try {
      final success = await _send(command);
      setState(ConnState.connected,
          success ? ok : '⚠️ Проектор не выполнил: так не умеет эта модель или он сейчас выключен.');
    } catch (e) {
      fail(netError(e));
    }
  }

  Future<void> _key(int code, String ok) => _run([0x02, 0x0F, 0x00, 0x00, 0x02, code, 0x00], ok);

  Future<void> _lens(int target, int drive, String ok) async {
    try {
      final success = await _send([0x02, 0x18, 0x00, 0x00, 0x02, target, drive]);
      if (success) {
        setState(ConnState.connected, ok);
        return;
      }
      // Нет мотора у объектива — пробуем цифровое увеличение
      if (target == 0x00) {
        await _key(drive < 0x80 ? 0x0F : 0x10, 'Цифровое увеличение');
      } else {
        setState(ConnState.connected, '⚠️ У этого проектора ручной фокус — кольцо на объективе.');
      }
    } catch (e) {
      fail(netError(e));
    }
  }

  Future<void> _input(List<int> codes, String name) async {
    try {
      for (final c in codes) {
        if (await _send([0x02, 0x03, 0x00, 0x00, 0x02, 0x01, c])) {
          setState(ConnState.connected, 'Вход: $name');
          return;
        }
      }
      setState(ConnState.connected, '⚠️ Нет такого входа у этого проектора.');
    } catch (e) {
      fail(netError(e));
    }
  }

  @override
  Future<void> connect() async {
    setState(ConnState.connecting);
    try {
      // Запрос ошибок (009) — просто проверка связи
      await _send([0x00, 0x88, 0x00, 0x00, 0x00]);
      setState(ConnState.connected, 'Проектор NEC на связи.');
    } catch (e) {
      fail(netError(e));
    }
  }

  @override
  Future<void> send(RKey key) async {
    switch (key) {
      case RKey.powerOn:
        return _run([0x02, 0x00, 0x00, 0x00, 0x00], 'Проектор включается…');
      case RKey.powerOff:
        return _run([0x02, 0x01, 0x00, 0x00, 0x00], 'Проектор выключается.');
      case RKey.picMuteOn:
        _picMute = true;
        return _run([0x02, 0x10, 0x00, 0x00, 0x00], 'Экран скрыт.');
      case RKey.picMuteOff:
        _picMute = false;
        return _run([0x02, 0x11, 0x00, 0x00, 0x00], 'Картинка вернулась.');
      case RKey.blank:
        _picMute = !_picMute;
        return _run([0x02, _picMute ? 0x10 : 0x11, 0x00, 0x00, 0x00],
            _picMute ? 'Экран скрыт.' : 'Картинка вернулась.');
      case RKey.soundMuteOn:
        _soundMute = true;
        return _run([0x02, 0x12, 0x00, 0x00, 0x00], 'Звук выключен.');
      case RKey.soundMuteOff:
        _soundMute = false;
        return _run([0x02, 0x13, 0x00, 0x00, 0x00], 'Звук включён.');
      case RKey.mute:
        _soundMute = !_soundMute;
        return _run([0x02, _soundMute ? 0x12 : 0x13, 0x00, 0x00, 0x00],
            _soundMute ? 'Звук выключен.' : 'Звук включён.');
      case RKey.allMuteOn:
        await _run([0x02, 0x10, 0x00, 0x00, 0x00], '');
        return _run([0x02, 0x12, 0x00, 0x00, 0x00], 'Картинка и звук скрыты.');
      case RKey.allMuteOff:
        await _run([0x02, 0x11, 0x00, 0x00, 0x00], '');
        return _run([0x02, 0x13, 0x00, 0x00, 0x00], 'Картинка и звук вернулись.');
      case RKey.zoomIn:
        return _lens(0x00, 0x02, 'Зум +');
      case RKey.zoomOut:
        return _lens(0x00, 0xFE, 'Зум −');
      case RKey.focusIn:
        return _lens(0x01, 0x02, 'Фокус +');
      case RKey.focusOut:
        return _lens(0x01, 0xFE, 'Фокус −');
      case RKey.hdmi1:
        return _input(const [0xA1, 0x1A], 'HDMI 1');
      case RKey.hdmi2:
        return _input(const [0xA2, 0x1B], 'HDMI 2');
      case RKey.pc:
        return _input(const [0x01], 'Компьютер');
      case RKey.video:
        return _input(const [0x06], 'Видео');
      case RKey.lan:
        return _input(const [0x20], 'Сеть');
      case RKey.usb:
        return _input(const [0x22, 0x1F], 'USB');
      default:
        {
          final code = _remoteKeys[key];
          if (code != null) return _key(code, _done[key] ?? '');
        }
    }
  }
}
