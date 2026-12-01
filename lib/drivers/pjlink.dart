// Проекторы по стандарту PJLink (Epson, BenQ, NEC, Optoma, Sony, Panasonic, Hitachi, Canon, ViewSonic…).
// Класс 1: питание, входы, чёрный экран, без звука, информация.
// Класс 2 (новые проекторы): стоп-кадр, громкость, названия входов, фильтр.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'driver.dart';

class _Closed implements Exception {}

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
      final line = _buf.substring(0, i).trim();
      if (line.isNotEmpty) _lines.add(line);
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
      if (_closed) throw _Closed();
      final w = Completer<void>();
      _wait = w;
      await w.future.timeout(const Duration(seconds: 6));
    }
    return _lines.removeAt(0);
  }

  Future<void> cancel() => _sub.cancel();
}

class _PjConn {
  _PjConn(this.socket, this.lines, this.prefix);

  final Socket socket;
  final _LineReader lines;
  String prefix;

  static Future<_PjConn> open(String ip, String password) async {
    final s = await Socket.connect(ip, 4352, timeout: const Duration(seconds: 4));
    final lines = _LineReader(s);
    try {
      final hello = await lines.next();
      var prefix = '';
      if (hello.startsWith('PJLINK ERRA')) {
        throw RemoteError('Неверный пароль PJLink.');
      } else if (hello.startsWith('PJLINK 1')) {
        final random = hello.split(' ').last;
        prefix = md5.convert(utf8.encode(random + password)).toString();
      } else if (!hello.startsWith('PJLINK 0')) {
        throw RemoteError('Это не похоже на проектор с PJLink.');
      }
      return _PjConn(s, lines, prefix);
    } catch (e) {
      await lines.cancel();
      s.destroy();
      if (e is _Closed) throw RemoteError('Проектор закрыл соединение.');
      rethrow;
    }
  }

  Future<String> send(String cmd) async {
    try {
      socket.add(latin1.encode('$prefix$cmd\r'));
      prefix = '';
      await socket.flush();
    } catch (_) {
      throw _Closed();
    }
    final r = await lines.next();
    if (r.contains('ERRA')) {
      throw RemoteError(
          'Нужен пароль PJLink. Удали проектор и добавь заново с паролем (он в сетевых настройках проектора).');
    }
    return r;
  }

  Future<void> close() async {
    await lines.cancel();
    socket.destroy();
  }
}

class PjInput {
  final String code;
  final String name;
  const PjInput(this.code, this.name);
}

class ProjectorInfo {
  String name = '';
  String maker = '';
  String model = '';
  int pjClass = 1;
  int? lampHours;
  int? filterHours;
  String power = '';
  List<String> problems = <String>[];
  List<PjInput> inputs = <PjInput>[];

  String get title {
    final parts = [maker, model].where((s) => s.isNotEmpty).join(' ');
    if (name.isNotEmpty && parts.isNotEmpty) return '$name ($parts)';
    return name.isNotEmpty ? name : (parts.isNotEmpty ? parts : 'Проектор');
  }
}

/// Значение ответа: "%1NAME=Epson" → "Epson". Ошибки (ERR1…) → null.
String? _value(String? r) {
  if (r == null) return null;
  final i = r.indexOf('=');
  if (i < 0) return null;
  final v = r.substring(i + 1).trim();
  if (v.startsWith('ERR')) return null;
  return v;
}

String _defaultInputName(String code) {
  final n = code.length > 1 ? code.substring(1) : '';
  switch (code[0]) {
    case '1':
      return 'Компьютер (VGA) $n';
    case '2':
      return 'Видео $n';
    case '3':
      return 'HDMI / цифровой $n';
    case '4':
      return 'USB / память $n';
    case '5':
      return 'Сеть $n';
    case '6':
      return 'Встроенный $n';
  }
  return 'Вход $code';
}

class PjLinkDriver extends RemoteDriver {
  PjLinkDriver(super.device);

  static const Map<RKey, String> _cmds = {
    RKey.powerOn: '%1POWR 1',
    RKey.powerOff: '%1POWR 0',
    RKey.picMuteOn: '%1AVMT 11',
    RKey.picMuteOff: '%1AVMT 10',
    RKey.soundMuteOn: '%1AVMT 21',
    RKey.soundMuteOff: '%1AVMT 20',
    RKey.allMuteOn: '%1AVMT 31',
    RKey.allMuteOff: '%1AVMT 30',
    RKey.freezeOn: '%2FREZ 1',
    RKey.freezeOff: '%2FREZ 0',
    RKey.volUp: '%2SVOL 1',
    RKey.volDown: '%2SVOL 0',
    RKey.hdmi1: '%1INPT 31',
    RKey.hdmi2: '%1INPT 32',
    RKey.pc: '%1INPT 11',
  };

  static const Map<RKey, String> _done = {
    RKey.powerOn: 'Проектор включается (обычно около минуты).',
    RKey.powerOff: 'Проектор выключается.',
    RKey.picMuteOn: 'Экран чёрный.',
    RKey.picMuteOff: 'Картинка вернулась.',
    RKey.soundMuteOn: 'Звук выключен.',
    RKey.soundMuteOff: 'Звук включён.',
    RKey.allMuteOn: 'Картинка и звук скрыты.',
    RKey.allMuteOff: 'Картинка и звук вернулись.',
    RKey.freezeOn: 'Стоп-кадр ❄️',
    RKey.freezeOff: 'Картинка снова идёт.',
    RKey.volUp: 'Громче 🔊',
    RKey.volDown: 'Тише 🔉',
    RKey.hdmi1: 'Вход: HDMI 1',
    RKey.hdmi2: 'Вход: HDMI 2',
    RKey.pc: 'Вход: Компьютер (VGA)',
  };

  ProjectorInfo? info;

  bool _freeze = false;
  bool _blank = false;
  bool _mute = false;

  @override
  Set<RKey> get supported => {..._cmds.keys, RKey.freeze, RKey.blank, RKey.mute};

  /// Отправляет команды по одному подключению. Ответы — в том же порядке.
  Future<List<String?>> _session(List<String> cmds) async {
    final out = <String?>[];
    _PjConn? conn;
    try {
      for (final c in cmds) {
        String? r;
        for (var attempt = 0; attempt < 2; attempt++) {
          final cur = conn ?? await _PjConn.open(device.ip, device.extra['password'] ?? '');
          conn = cur;
          try {
            r = await cur.send(c);
            break;
          } on _Closed {
            await cur.close();
            conn = null;
            if (attempt == 1) throw RemoteError('Проектор закрыл соединение.');
          }
        }
        out.add(r);
      }
    } finally {
      await conn?.close();
    }
    return out;
  }

  String _errorText(String cmd, String r) {
    if (r.endsWith('ERR1')) {
      return cmd.startsWith('%2')
          ? 'Этот проектор так не умеет (нужен PJLink класса 2).'
          : 'Проектор не понял команду.';
    }
    if (r.endsWith('ERR2')) return 'Сейчас это недоступно (например, нет такого входа).';
    if (r.endsWith('ERR3')) return 'Проектор сейчас занят (выключен, греется или остывает). Подожди минуту.';
    if (r.endsWith('ERR4')) return 'Проектор сообщает о неисправности. Посмотри на сам проектор.';
    return '';
  }

  Future<void> _run(String cmd, String okText) async {
    try {
      final r = (await _session([cmd])).first ?? '';
      final err = _errorText(cmd, r);
      if (err.isNotEmpty) {
        setState(ConnState.connected, '⚠️ $err');
        return;
      }
      setState(ConnState.connected, okText);
    } catch (e) {
      fail(netError(e));
    }
  }

  /// Читает всё о проекторе: имя, модель, лампа, ошибки, входы.
  Future<ProjectorInfo> loadInfo() async {
    final i = ProjectorInfo();
    final first = await _session(const [
      '%1CLSS ?',
      '%1NAME ?',
      '%1INF1 ?',
      '%1INF2 ?',
      '%1POWR ?',
      '%1LAMP ?',
      '%1ERST ?',
    ]);
    i.pjClass = (_value(first[0]) ?? '1').startsWith('2') ? 2 : 1;
    i.name = _value(first[1]) ?? '';
    i.maker = _value(first[2]) ?? '';
    i.model = _value(first[3]) ?? '';
    i.power = _powerText(first[4] ?? '');
    final lamp = _value(first[5]);
    if (lamp != null) i.lampHours = int.tryParse(lamp.split(' ').first);
    final erst = _value(first[6]);
    if (erst != null && erst.length >= 6) {
      const names = ['вентилятор', 'лампа', 'перегрев', 'открыта крышка', 'фильтр', 'другое'];
      for (var k = 0; k < 6; k++) {
        if (erst[k] == '1') i.problems.add('Внимание: ${names[k]}');
        if (erst[k] == '2') i.problems.add('Ошибка: ${names[k]}');
      }
    }

    final prefix = i.pjClass == 2 ? '%2' : '%1';
    final more = await _session(['${prefix}INST ?', if (i.pjClass == 2) '%2FILT ?']);
    final codes = (_value(more[0]) ?? '').split(' ').where((c) => c.length == 2).toList();
    if (i.pjClass == 2 && more.length > 1) {
      i.filterHours = int.tryParse(_value(more[1]) ?? '');
    }
    var names = <String?>[];
    if (i.pjClass == 2 && codes.isNotEmpty) {
      try {
        names = await _session([for (final c in codes) '%2INNM ?$c']);
      } catch (_) {}
    }
    for (var k = 0; k < codes.length; k++) {
      final n = k < names.length ? _value(names[k]) : null;
      i.inputs.add(PjInput(codes[k], (n != null && n.isNotEmpty) ? n : _defaultInputName(codes[k]).trim()));
    }
    info = i;
    return i;
  }

  Future<void> selectInput(PjInput input) async {
    final cls = info?.pjClass == 2 ? '%2' : '%1';
    await _run('${cls}INPT ${input.code}', 'Вход: ${input.name}');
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
      final i = await loadInfo();
      final warn = i.problems.isEmpty ? '' : '\n⚠️ ${i.problems.join(', ')}';
      setState(ConnState.connected, '${i.power}$warn');
    } catch (e) {
      fail(netError(e));
    }
  }

  @override
  Future<void> send(RKey key) async {
    if (key == RKey.freeze) {
      _freeze = !_freeze;
      key = _freeze ? RKey.freezeOn : RKey.freezeOff;
    } else if (key == RKey.blank) {
      _blank = !_blank;
      key = _blank ? RKey.picMuteOn : RKey.picMuteOff;
    } else if (key == RKey.mute) {
      _mute = !_mute;
      key = _mute ? RKey.soundMuteOn : RKey.soundMuteOff;
    }
    final c = _cmds[key];
    if (c == null) return;
    await _run(c, _done[key] ?? '');
  }
}
