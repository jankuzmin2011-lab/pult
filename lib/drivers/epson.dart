// Проекторы Epson по сети. Подключается сам, перебирая способы:
// 1) ESC/VP.net (порт 3629) — больше всего функций;
// 2) PJLink (порт 4352) — если ESC/VP.net выключен в меню;
// 3) Веб-управление (порт 80) — если включено только оно.
// Пароли по умолчанию пробует сам: пустой и «admin».
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../models.dart';
import 'driver.dart';
import 'epson_web.dart';
import 'pjlink.dart';

class EpsonDriver extends RemoteDriver {
  EpsonDriver(super.device);

  /// Как сейчас подключены: escvp / pjlink / web.
  String mode = 'escvp';
  PjLinkDriver? _pj;
  EpsonWeb? _web;
  DateTime _lastIo = DateTime.fromMillisecondsSinceEpoch(0);

  /// PJLink-подключение (если Epson управляется через PJLink).
  PjLinkDriver? get pjlink => mode == 'pjlink' ? _pj : null;

  Socket? _socket;
  StreamSubscription<Uint8List>? _sub;
  final List<int> _buf = <int>[];
  Completer<void>? _wake;
  bool _closed = true;
  Future<void> _queue = Future<void>.value();

  bool? _origV;
  bool? _origH;
  bool _blank = false;
  bool _freeze = false;
  String? _origSource;
  int _srcIndex = -1;
  static const List<String> _sources = ['30', 'A0', '10', '11', '41', '52', '53', '56'];

  static const Map<RKey, String> _simple = {
    RKey.powerOn: 'PWR ON',
    RKey.powerOff: 'PWR OFF',
    RKey.freezeOn: 'FREEZE ON',
    RKey.freezeOff: 'FREEZE OFF',
    RKey.picMuteOn: 'MUTE ON',
    RKey.picMuteOff: 'MUTE OFF',
    RKey.allMuteOn: 'MUTE ON',
    RKey.allMuteOff: 'MUTE OFF',
    RKey.volUp: 'VOL INC',
    RKey.volDown: 'VOL DEC',
    RKey.zoomIn: 'ZOOM INC',
    RKey.zoomOut: 'ZOOM DEC',
    RKey.focusIn: 'FOCUS INC',
    RKey.focusOut: 'FOCUS DEC',
    RKey.autoAdjust: 'KEY 4A',
    RKey.hdmi1: 'SOURCE 30',
    RKey.hdmi2: 'SOURCE A0',
    RKey.pc: 'SOURCE 10',
    RKey.video: 'SOURCE 41',
    RKey.usb: 'SOURCE 52',
    RKey.lan: 'SOURCE 53',
  };

  static const Map<RKey, String> _done = {
    RKey.powerOn: 'Проектор включается (около минуты)…',
    RKey.powerOff: 'Проектор выключается.',
    RKey.freezeOn: 'Стоп-кадр ❄️',
    RKey.freezeOff: 'Картинка снова идёт.',
    RKey.picMuteOn: 'Экран скрыт.',
    RKey.picMuteOff: 'Картинка вернулась.',
    RKey.allMuteOn: 'Экран и звук скрыты.',
    RKey.allMuteOff: 'Картинка и звук вернулись.',
    RKey.volUp: 'Громче 🔊',
    RKey.volDown: 'Тише 🔉',
    RKey.zoomIn: 'Зум +',
    RKey.zoomOut: 'Зум −',
    RKey.focusIn: 'Фокус +',
    RKey.focusOut: 'Фокус −',
    RKey.autoAdjust: 'Автонастройка картинки',
    RKey.hdmi1: 'Вход: HDMI 1',
    RKey.hdmi2: 'Вход: HDMI 2',
    RKey.pc: 'Вход: Компьютер',
    RKey.video: 'Вход: Видео',
    RKey.usb: 'Вход: USB',
    RKey.lan: 'Вход: Сеть (LAN)',
  };

  @override
  Set<RKey> get supported {
    final pj = _pj;
    if (mode == 'pjlink' && pj != null) return pj.supported;
    return _escSupported;
  }

  static final Set<RKey> _escSupported = {
        ..._simple.keys,
        RKey.power,
        RKey.freeze,
        RKey.blank,
        RKey.flipOn,
        RKey.flipOff,
        RKey.blueScreen,
        RKey.aspect,
        RKey.colorMode,
        RKey.blackScreen,
        RKey.logoScreen,
        RKey.mirror,
        RKey.ceiling,
        RKey.ecoToggle,
        RKey.nextSource,
        RKey.sourceRestore,
        RKey.keystoneUp,
        RKey.keystoneDown,
      };

  @override
  String get via => mode == 'pjlink' ? 'Wi-Fi • PJLink' : (mode == 'web' ? 'Wi-Fi • Веб' : 'Wi-Fi • ESC/VP');

  // ---------- соединение ----------

  void _onData(Uint8List d) {
    _buf.addAll(d);
    final w = _wake;
    _wake = null;
    if (w != null && !w.isCompleted) w.complete();
  }

  void _onDone() {
    _closed = true;
    _socket = null;
    final w = _wake;
    _wake = null;
    if (w != null && !w.isCompleted) w.complete();
  }

  Future<List<int>> _readBytes(int n) async {
    while (_buf.length < n) {
      if (_closed) throw RemoteError('Проектор закрыл соединение.');
      final w = Completer<void>();
      _wake = w;
      await w.future.timeout(const Duration(seconds: 6));
    }
    final out = _buf.sublist(0, n);
    _buf.removeRange(0, n);
    return out;
  }

  /// Читает ответ до двоеточия «:».
  Future<String> _readReply(Duration timeout) async {
    final end = DateTime.now().add(timeout);
    while (true) {
      final i = _buf.indexOf(0x3A);
      if (i >= 0) {
        final text = latin1.decode(_buf.sublist(0, i)).trim();
        _buf.removeRange(0, i + 1);
        return text;
      }
      if (_closed) throw RemoteError('Проектор закрыл соединение.');
      final left = end.difference(DateTime.now());
      if (left.isNegative) throw TimeoutException('epson');
      final w = Completer<void>();
      _wake = w;
      await w.future.timeout(left);
    }
  }

  List<String> _passwords() {
    final saved = device.extra['password'] ?? '';
    return <String>{saved, '', 'admin'}.toList();
  }

  Future<void> _open() async {
    if (_socket != null && !_closed) {
      // Долго молчали — проектор мог тихо закрыть связь. Открываем заново.
      if (DateTime.now().difference(_lastIo) < const Duration(seconds: 40)) return;
      _close();
    }
    RemoteError? authErr;
    for (final pwd in _passwords()) {
      final code = await _handshake(pwd);
      if (code == 0x20) {
        if (pwd != (device.extra['password'] ?? '')) {
          device.extra['password'] = pwd;
          unawaited(Storage.instance.save());
        }
        _lastIo = DateTime.now();
        return;
      }
      _close();
      if (code == 0x41) {
        authErr = RemoteError('Проектор просит пароль. Нажмите «Ввести пароль».\n'
            'Это «Пароль монитора» (Monitor Password) в меню «Сеть».');
        continue;
      }
      if (code == 0x53) {
        throw RemoteError('Проектором сейчас управляет другая программа (например, iProjection на компьютере). '
            'Закройте её и нажмите «Повторить».');
      }
      if (code == 0x43 || code == 0x45 || code == 0x55) {
        throw RemoteError('Проектор не пускает команды. В меню проектора: «Сеть» → «Другое» → '
            '«Связь команд» (Command Communication) → «Совместимо» (Compatible).');
      }
      throw RemoteError('Проектор не принял подключение (код $code).');
    }
    throw authErr ?? RemoteError('Проектор просит пароль.');
  }

  /// Одно «рукопожатие» ESC/VP.net. Возвращает код ответа (0x20 — всё хорошо).
  Future<int> _handshake(String pwd) async {
    _buf.clear();
    final s = await Socket.connect(device.ip, 3629, timeout: const Duration(seconds: 4));
    _socket = s;
    _closed = false;
    _sub = s.listen(_onData, onDone: _onDone, onError: (Object _) => _onDone(), cancelOnError: true);
    final header = <int>[
      ...ascii.encode('ESC/VP.net'),
      0x10, // версия 1.0
      0x03, // CONNECT
      0x00, 0x00,
      0x00, // статус: запрос
      pwd.isEmpty ? 0 : 1, // число доп. заголовков
    ];
    if (pwd.isNotEmpty) {
      final p = ascii.encode(pwd.length > 16 ? pwd.substring(0, 16) : pwd);
      header..add(0x01)..add(0x01)..addAll(p)..addAll(List<int>.filled(16 - p.length, 0));
    }
    s.add(header);
    await s.flush();
    final resp = await _readBytes(16);
    final status = resp[14];
    final extraHeaders = resp[15];
    if (extraHeaders > 0) {
      try {
        await _readBytes(18 * extraHeaders);
      } catch (_) {}
    }
    return status;
  }

  void _close() {
    final sub = _sub;
    final s = _socket;
    _sub = null;
    _socket = null;
    _closed = true;
    sub?.cancel();
    s?.destroy();
  }

  /// Одна команда. Возвращает ответ (для запросов «?») или бросает ошибку.
  Future<String> _cmd(String command, {Duration timeout = const Duration(seconds: 8)}) {
    final web = _web;
    if (mode == 'web' && web != null) return web.command(command);
    final c = Completer<String>();
    _queue = _queue.then<void>((_) async {
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          await _open();
          _buf.clear();
          _socket!.add(latin1.encode('$command\r'));
          await _socket!.flush();
          final r = await _readReply(timeout);
          _lastIo = DateTime.now();
          if (r.contains('ERR')) {
            c.completeError(RemoteError('ERR'));
          } else {
            c.complete(r);
          }
          return;
        } catch (e) {
          _close();
          if (attempt == 1 || e is RemoteError) {
            c.completeError(e);
            return;
          }
        }
      }
    }).catchError((Object _) {});
    return c.future;
  }

  Future<String?> _get(String query) async {
    try {
      final r = await _cmd('$query?');
      final i = r.indexOf('=');
      return i >= 0 ? r.substring(i + 1).trim() : r;
    } catch (_) {
      return null;
    }
  }

  // ---------- команды ----------

  @override
  Future<void> connect() async {
    setState(ConnState.connecting, 'Ищу проектор…');
    _dropAlt();
    final saved = device.extra['mode'];
    final order = <String>['escvp', 'pjlink', 'web'];
    if (saved != null && order.remove(saved)) order.insert(0, saved);
    String? lastErr;
    var needPwd = false;
    for (final m in order) {
      if (disposed) return;
      try {
        final msg = await _tryMode(m);
        if (msg == null) continue;
        mode = m;
        if (device.extra['mode'] != m) {
          device.extra['mode'] = m;
          unawaited(Storage.instance.save());
        }
        needsPassword = false;
        setState(ConnState.connected, msg);
        return;
      } on RemoteError catch (e) {
        lastErr ??= e.message;
        if (e.message.toLowerCase().contains('пароль')) needPwd = true;
      } catch (e) {
        lastErr ??= netError(e);
      }
    }
    _close();
    _dropAlt();
    mode = 'escvp';
    final diag = await EpsonDoctor.explain(device.ip, needPassword: needPwd);
    fail(diag ?? lastErr ?? 'Не получилось подключиться к проектору.');
    if (needPwd) needsPassword = true;
  }

  /// Пробует один способ. Возвращает текст «что с проектором» или null, если способ недоступен.
  Future<String?> _tryMode(String m) async {
    switch (m) {
      case 'escvp':
        {
          setState(ConnState.connecting, 'Подключаюсь (ESC/VP.net)…');
          mode = 'escvp';
          try {
            await _open();
          } on SocketException {
            return null;
          } on TimeoutException {
            _close();
            return null;
          }
          final p = await _get('PWR');
          final lamp = await _get('LAMP');
          return '${_powerText(p)}${lamp != null ? '\nЛампа: $lamp ч' : ''}';
        }
      case 'pjlink':
        {
          if (!await _portOpen(4352)) return null;
          setState(ConnState.connecting, 'Подключаюсь (PJLink)…');
          final pj = PjLinkDriver(device);
          await pj.connect();
          if (pj.st != ConnState.connected) {
            final msg = pj.status.value.message;
            pj.dispose();
            if (msg.toLowerCase().contains('пароль')) throw RemoteError(msg);
            return null;
          }
          _pj = pj;
          pj.status.addListener(_mirrorPj);
          return pj.status.value.message;
        }
      default:
        {
          if (!await _portOpen(80)) return null;
          setState(ConnState.connecting, 'Подключаюсь (веб-управление)…');
          final web = EpsonWeb(device.ip, device.extra['password'] ?? '');
          if (!await web.probe()) {
            web.close();
            return null;
          }
          _web = web;
          mode = 'web';
          final p = await _get('PWR');
          return '${_powerText(p)}\nУправление через веб.';
        }
    }
  }

  Future<bool> _portOpen(int port) async {
    try {
      final s = await Socket.connect(device.ip, port, timeout: const Duration(seconds: 3));
      s.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  void _mirrorPj() {
    final pj = _pj;
    if (pj == null || disposed) return;
    final v = pj.status.value;
    if (v.state == ConnState.error) {
      needsPassword = pj.needsPassword;
      fail(v.message);
    } else {
      setState(v.state, v.message);
    }
  }

  void _dropAlt() {
    final pj = _pj;
    if (pj != null) {
      pj.status.removeListener(_mirrorPj);
      pj.dispose();
    }
    _pj = null;
    _web?.close();
    _web = null;
  }

  String _powerText(String? p) {
    switch (p) {
      case '01':
        return 'Проектор Epson включён.';
      case '02':
        return 'Проектор греется…';
      case '03':
        return 'Проектор остывает…';
      case '00':
      case '04':
        return 'Проектор Epson в режиме ожидания.';
      case '05':
        return '⚠️ Проектор сообщает об ошибке.';
    }
    return 'Проектор Epson на связи.';
  }

  Future<void> _run(String command, String ok) async {
    try {
      await _cmd(command, timeout: command.startsWith('PWR') ? const Duration(seconds: 40) : const Duration(seconds: 8));
      setState(ConnState.connected, ok);
    } on RemoteError catch (e) {
      if (e.message == 'ERR') {
        setState(ConnState.connected,
            '⚠️ Проектор не выполнил: так не умеет эта модель или он сейчас выключен/греется.');
      } else {
        fail(e.message);
      }
    } catch (e) {
      fail(netError(e));
    }
  }

  Future<void> _cycle(String cmd, List<String> values, String label) async {
    final cur = await _get(cmd);
    var i = cur == null ? -1 : values.indexOf(cur);
    for (var n = 0; n < values.length; n++) {
      i = (i + 1) % values.length;
      try {
        await _cmd('$cmd ${values[i]}');
        setState(ConnState.connected, '$label: ${values[i]}');
        return;
      } catch (_) {}
    }
    setState(ConnState.connected, '⚠️ Не получилось переключить.');
  }

  @override
  Future<void> send(RKey key) async {
    final pj = _pj;
    if (mode == 'pjlink' && pj != null) return pj.send(key);
    final simple = _simple[key];
    if (simple != null) {
      if (key == RKey.freezeOn) _freeze = true;
      if (key == RKey.freezeOff) _freeze = false;
      if (key == RKey.picMuteOn || key == RKey.allMuteOn) _blank = true;
      if (key == RKey.picMuteOff || key == RKey.allMuteOff) _blank = false;
      await _run(simple, _done[key] ?? '');
      return;
    }
    switch (key) {
      case RKey.power:
        {
          final p = await _get('PWR');
          await _run(p == '01' || p == '02' ? 'PWR OFF' : 'PWR ON',
              p == '01' || p == '02' ? 'Проектор выключается.' : 'Проектор включается…');
        }
      case RKey.freeze:
        {
          _freeze = !_freeze;
          await _run(_freeze ? 'FREEZE ON' : 'FREEZE OFF', _freeze ? 'Стоп-кадр ❄️' : 'Картинка снова идёт.');
        }
      case RKey.blank:
        {
          _blank = !_blank;
          await _run(_blank ? 'MUTE ON' : 'MUTE OFF', _blank ? 'Экран скрыт.' : 'Картинка вернулась.');
        }
      case RKey.blueScreen:
        {
          try {
            await _cmd('MSEL 01');
          } catch (_) {}
          _blank = true;
          await _run('MUTE ON', 'Синий экран 🔵');
        }
      case RKey.flipOn:
        {
          final v = await _get('VREVERSE');
          final h = await _get('HREVERSE');
          _origV ??= v == 'ON';
          _origH ??= h == 'ON';
          try {
            await _cmd('VREVERSE ${_origV! ? 'OFF' : 'ON'}');
            await _cmd('HREVERSE ${_origH! ? 'OFF' : 'ON'}');
            setState(ConnState.connected, 'Картинка вверх ногами 🙃');
          } catch (e) {
            setState(ConnState.connected, '⚠️ Не получилось перевернуть (проектор занят или так не умеет).');
          }
        }
      case RKey.flipOff:
        {
          final ov = _origV ?? false;
          final oh = _origH ?? false;
          try {
            await _cmd('VREVERSE ${ov ? 'ON' : 'OFF'}');
            await _cmd('HREVERSE ${oh ? 'ON' : 'OFF'}');
            _origV = null;
            _origH = null;
            setState(ConnState.connected, 'Картинка снова нормальная.');
          } catch (e) {
            setState(ConnState.connected, '⚠️ Не получилось вернуть.');
          }
        }
      case RKey.aspect:
        {
          await _cycle('ASPECT', const ['00', '10', '20', '30', '40', '50', '60'], 'Формат');
        }
      case RKey.colorMode:
        {
          await _cycle('CMODE', const ['01', '04', '05', '06', '08', '0C', '10', '11', '12', '14'], 'Режим цвета');
        }
      case RKey.blackScreen:
        {
          try {
            await _cmd('MSEL 00');
          } catch (_) {}
          _blank = true;
          await _run('MUTE ON', 'Чёрный экран ⬛');
        }
      case RKey.logoScreen:
        {
          try {
            await _cmd('MSEL 02');
          } catch (_) {}
          _blank = true;
          await _run('MUTE ON', 'Заставка-логотип вместо картинки');
        }
      case RKey.mirror:
        {
          final h = await _get('HREVERSE');
          await _run('HREVERSE ${h == 'ON' ? 'OFF' : 'ON'}', 'Зеркало 🪞');
        }
      case RKey.ceiling:
        {
          final v = await _get('VREVERSE');
          await _run('VREVERSE ${v == 'ON' ? 'OFF' : 'ON'}', 'Переворот по вертикали');
        }
      case RKey.ecoToggle:
        {
          final l = await _get('LUMINANCE');
          await _run('LUMINANCE ${l == '01' ? '00' : '01'}', l == '01' ? 'Яркость: обычная 🔆' : 'Яркость: эко 🌙');
        }
      case RKey.keystoneUp:
        await _run('VKEYSTONE INC', 'Трапеция +');
      case RKey.keystoneDown:
        await _run('VKEYSTONE DEC', 'Трапеция −');
      case RKey.nextSource:
        {
          _origSource ??= await _get('SOURCE');
          for (var n = 0; n < _sources.length; n++) {
            _srcIndex = (_srcIndex + 1) % _sources.length;
            try {
              await _cmd('SOURCE ${_sources[_srcIndex]}', timeout: const Duration(seconds: 10));
              setState(ConnState.connected, 'Вход переключён 🎰');
              return;
            } catch (_) {}
          }
          setState(ConnState.connected, '⚠️ Не получилось переключить вход.');
        }
      case RKey.sourceRestore:
        {
          final o = _origSource;
          if (o != null) {
            await _run('SOURCE $o', 'Вход вернулся обратно');
            _origSource = null;
            _srcIndex = -1;
          }
        }
      default:
        return;
    }
  }

  @override
  List<ExtraAction> get extras => mode == 'pjlink' ? (_pj?.extras ?? const []) : _escExtras;

  List<ExtraAction> get _escExtras => [
        ExtraAction('🔵', 'Синий экран', (_) => send(RKey.blueScreen)),
        ExtraAction('⬛', 'Чёрный экран', (_) async {
          try {
            await _cmd('MSEL 00');
          } catch (_) {}
          _blank = true;
          await _run('MUTE ON', 'Чёрный экран ⬛');
        }),
        ExtraAction('🙃', 'Перевернуть картинку', (_) => send(RKey.flipOn)),
        ExtraAction('🙂', 'Вернуть картинку', (_) => send(RKey.flipOff)),
        ExtraAction('🔆', 'Яркость: обычная', (_) => _run('LUMINANCE 00', 'Яркость: обычная')),
        ExtraAction('🌙', 'Яркость: эко', (_) => _run('LUMINANCE 01', 'Яркость: эко')),
      ];

  @override
  void dispose() {
    super.dispose();
    _close();
    _dropAlt();
  }
}
