// Проекторы по стандарту PJLink (Epson, BenQ, NEC, Optoma, Sony, Panasonic, Hitachi, Canon, ViewSonic…).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'driver.dart';

class _LineReader {
  _LineReader(Socket s) {
    _sub = s.listen(_onData, onDone: _onDone, onError: (Object _) => _onDone());
  }

  late final StreamSubscription<Uint8List> _sub;
  String _buf = '';
  final List<String> _lines = <String>[];
  Completer<void>? _wait;
  bool _closed = false;

  void _onData(Uint8List d) {
    _buf += latin1.decode(d, allowInvalid: true);
    var i = _buf.indexOf('\r');
    while (i >= 0) {
      _lines.add(_buf.substring(0, i).trim());
      _buf = _buf.substring(i + 1);
      i = _buf.indexOf('\r');
    }
    _wake();
  }

  void _onDone() {
    _closed = true;
    _wake();
  }

  void _wake() {
    final w = _wait;
    _wait = null;
    if (w != null && !w.isCompleted) w.complete();
  }

  Future<String> next() async {
    while (_lines.isEmpty) {
      if (_closed) throw RemoteError('Проектор закрыл соединение.');
      final w = Completer<void>();
      _wait = w;
      await w.future.timeout(const Duration(seconds: 6));
    }
    return _lines.removeAt(0);
  }

  Future<void> cancel() => _sub.cancel();
}

class PjLinkDriver extends RemoteDriver {
  PjLinkDriver(super.device);

  static const Map<RKey, String> _cmds = {
    RKey.powerOn: 'POWR 1',
    RKey.powerOff: 'POWR 0',
    RKey.picMuteOn: 'AVMT 31',
    RKey.picMuteOff: 'AVMT 30',
    RKey.hdmi1: 'INPT 31',
    RKey.hdmi2: 'INPT 32',
    RKey.pc: 'INPT 11',
  };

  static const Map<RKey, String> _done = {
    RKey.powerOn: 'Проектор включается (обычно около минуты).',
    RKey.powerOff: 'Проектор выключается.',
    RKey.picMuteOn: 'Картинка скрыта.',
    RKey.picMuteOff: 'Картинка показана.',
    RKey.hdmi1: 'Вход: HDMI 1',
    RKey.hdmi2: 'Вход: HDMI 2',
    RKey.pc: 'Вход: Компьютер (VGA)',
  };

  @override
  Set<RKey> get supported => _cmds.keys.toSet();

  Future<String> _cmd(String c) async {
    final s = await Socket.connect(device.ip, 4352, timeout: const Duration(seconds: 4));
    final lines = _LineReader(s);
    try {
      final hello = await lines.next();
      var prefix = '';
      if (hello.startsWith('PJLINK ERRA')) {
        throw RemoteError('Неверный пароль PJLink.');
      } else if (hello.startsWith('PJLINK 1')) {
        final random = hello.split(' ').last;
        final password = device.extra['password'] ?? '';
        prefix = md5.convert(utf8.encode(random + password)).toString();
      } else if (!hello.startsWith('PJLINK 0')) {
        throw RemoteError('Это не похоже на проектор с PJLink.');
      }
      s.add(latin1.encode('$prefix%1$c\r'));
      await s.flush();
      final r = await lines.next();
      if (r.contains('ERRA')) {
        throw RemoteError('Нужен пароль PJLink. Удали проектор и добавь заново с паролем (он в сетевых настройках проектора).');
      }
      if (r.endsWith('ERR3')) {
        throw RemoteError('Проектор сейчас занят (греется или остывает). Подожди минуту.');
      }
      if (r.endsWith('ERR2')) throw RemoteError('У проектора нет такого входа.');
      if (r.endsWith('ERR1') || r.endsWith('ERR4')) throw RemoteError('Проектор не понял команду.');
      return r;
    } finally {
      await lines.cancel();
      s.destroy();
    }
  }

  String _powerText(String r) {
    if (r.endsWith('=1')) return 'Проектор включён.';
    if (r.endsWith('=0')) return 'Проектор выключен (в режиме ожидания).';
    if (r.endsWith('=2')) return 'Проектор остывает…';
    if (r.endsWith('=3')) return 'Проектор греется…';
    return 'Проектор на связи.';
  }

  @override
  Future<void> connect() async {
    setState(ConnState.connecting);
    try {
      final r = await _cmd('POWR ?');
      setState(ConnState.connected, _powerText(r));
    } catch (e) {
      fail(netError(e));
    }
  }

  @override
  Future<void> send(RKey key) async {
    final c = _cmds[key];
    if (c == null) return;
    try {
      await _cmd(c);
      setState(ConnState.connected, _done[key] ?? '');
    } catch (e) {
      fail(netError(e));
    }
  }
}
