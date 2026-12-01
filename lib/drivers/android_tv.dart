// Xiaomi / Android TV / Google TV (а также проекторы на Android TV).
// Протокол "Android TV Remote v2" — тот же, что у официального приложения Google TV.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../models.dart';
import '../util/cert.dart';
import '../util/protobuf.dart';
import 'driver.dart';

class _NeedPairing implements Exception {}

class AndroidTvDriver extends RemoteDriver {
  AndroidTvDriver(super.device);

  static const Map<RKey, int> _keyCodes = {
    RKey.power: 26,
    RKey.up: 19,
    RKey.down: 20,
    RKey.left: 21,
    RKey.right: 22,
    RKey.ok: 23,
    RKey.back: 4,
    RKey.home: 3,
    RKey.menu: 82,
    RKey.settings: 176,
    RKey.input: 178,
    RKey.volUp: 24,
    RKey.volDown: 25,
    RKey.mute: 164,
    RKey.chUp: 166,
    RKey.chDown: 167,
    RKey.play: 126,
    RKey.pause: 127,
    RKey.stop: 86,
    RKey.rewind: 89,
    RKey.forward: 90,
    RKey.prev: 88,
    RKey.next: 87,
  };

  // PING | KEY | POWER | VOLUME | APP_LINK
  static const int _wantedFeatures = 1 | 2 | 32 | 64 | 512;

  ClientCert? _cert;
  SecureSocket? _remote;
  StreamSubscription<Uint8List>? _remoteSub;
  Completer<void>? _ready;
  int _features = _wantedFeatures;

  SecureSocket? _pair;
  StreamSubscription<Uint8List>? _pairSub;
  Completer<void>? _pairWait;

  @override
  Set<RKey> get supported => {..._keyCodes.keys, RKey.youtube, RKey.netflix};

  SecurityContext _ctx() {
    final c = _cert!;
    return SecurityContext(withTrustedRoots: false)
      ..useCertificateChainBytes(utf8.encode(c.certPem))
      ..usePrivateKeyBytes(utf8.encode(c.keyPem));
  }

  @override
  Future<void> connect() async {
    if (st == ConnState.connecting) return;
    if (_cert == null) {
      setState(ConnState.connecting, 'Первый запуск: готовлю ключ безопасности (до минуты)…');
    } else {
      setState(ConnState.connecting);
    }
    try {
      _cert ??= await Storage.instance.clientCert();
      if (!device.paired) {
        await _startPairing();
        return;
      }
      await _connectRemote();
    } on _NeedPairing {
      await _repair();
    } on TlsException {
      await _repair();
    } catch (e) {
      fail(netError(e));
    }
  }

  Future<void> _repair() async {
    device.extra.remove('paired');
    await Storage.instance.save();
    try {
      await _startPairing();
    } catch (e) {
      fail(netError(e));
    }
  }

  // ---------- Управление (порт 6466) ----------

  Future<void> _connectRemote() async {
    await _closeRemote();
    final sock = await SecureSocket.connect(
      device.ip,
      6466,
      context: _ctx(),
      onBadCertificate: (_) => true,
      timeout: const Duration(seconds: 5),
    );
    _remote = sock;
    final reader = DelimitedReader();
    final ready = Completer<void>();
    _ready = ready;
    _remoteSub = sock.listen(
      (data) {
        for (final m in reader.add(data)) {
          try {
            _onRemoteMessage(ProtoMsg(m));
          } catch (_) {}
        }
      },
      onError: (Object e) {
        if (!ready.isCompleted) ready.completeError(_NeedPairing());
        _lost();
      },
      onDone: () {
        if (!ready.isCompleted) ready.completeError(_NeedPairing());
        _lost();
      },
      cancelOnError: true,
    );
    await ready.future.timeout(const Duration(seconds: 8));
    setState(ConnState.connected);
  }

  void _lost() {
    _remote = null;
    if (disposed) return;
    if (st == ConnState.connected) {
      setState(ConnState.idle, 'Связь потеряна. Нажми любую кнопку — подключусь снова.');
    }
  }

  void _markReady() {
    final r = _ready;
    if (r != null && !r.isCompleted) r.complete();
  }

  void _sendRemote(ProtoWriter w) {
    try {
      _remote?.add(w.delimited());
    } catch (_) {}
  }

  void _onRemoteMessage(ProtoMsg m) {
    final cfg = m.msg(1);
    if (cfg != null) {
      final tvFeatures = cfg.intOf(1);
      _features = tvFeatures == 0 ? _wantedFeatures : (_wantedFeatures & tvFeatures);
      final info = ProtoWriter()
        ..int32(3, 1)
        ..string(4, '1')
        ..string(5, 'atvremote')
        ..string(6, '1.0.0');
      final conf = ProtoWriter()
        ..int32(1, _features)
        ..message(2, info);
      _sendRemote(ProtoWriter()..message(1, conf));
      Future<void>.delayed(const Duration(milliseconds: 1500), _markReady);
      return;
    }
    if (m.has(2)) {
      final active = ProtoWriter()..int32(1, _features);
      _sendRemote(ProtoWriter()..message(2, active));
      _markReady();
      return;
    }
    final ping = m.msg(8);
    if (ping != null) {
      final pong = ProtoWriter()..int32(1, ping.intOf(1));
      _sendRemote(ProtoWriter()..message(9, pong));
    }
  }

  @override
  Future<void> send(RKey key) async {
    if (!await ensureConnected()) return;
    if (key == RKey.youtube || key == RKey.netflix) {
      final link = key == RKey.youtube ? 'https://www.youtube.com' : 'https://www.netflix.com/title';
      final req = ProtoWriter()..string(1, link);
      _sendRemote(ProtoWriter()..message(90, req));
      return;
    }
    final code = _keyCodes[key];
    if (code == null) return;
    final inject = ProtoWriter()
      ..int32(1, code)
      ..int32(2, 3); // SHORT — короткое нажатие
    _sendRemote(ProtoWriter()..message(10, inject));
  }

  Future<void> _openLink(String link) async {
    if (!await ensureConnected()) return;
    final req = ProtoWriter()..string(1, link);
    _sendRemote(ProtoWriter()..message(90, req));
    setState(ConnState.connected, 'Открываю на телевизоре…');
  }

  @override
  List<ExtraAction> get extras => [
        ExtraAction('🔎', 'Найти видео на YouTube', (t) {
          return _openLink('https://www.youtube.com/results?search_query=${Uri.encodeQueryComponent(t)}');
        }, askText: 'Что найти? Например: смешные коты'),
        ExtraAction('🔗', 'Открыть ссылку на телевизоре', (t) {
          return _openLink(t.startsWith('http') ? t : 'https://$t');
        }, askText: 'Ссылка, например на видео YouTube'),
        ExtraAction('▶️', 'Открыть YouTube', (_) => _openLink('https://www.youtube.com')),
        ExtraAction('🎬', 'Открыть Netflix', (_) => _openLink('https://www.netflix.com/title')),
      ];

  // ---------- Сопряжение (порт 6467) ----------

  Future<void> _startPairing() async {
    setState(ConnState.connecting, 'Подключаюсь к телевизору…');
    await _closePair();
    final sock = await SecureSocket.connect(
      device.ip,
      6467,
      context: _ctx(),
      onBadCertificate: (_) => true,
      timeout: const Duration(seconds: 5),
    );
    _pair = sock;
    final reader = DelimitedReader();
    _pairSub = sock.listen(
      (data) {
        for (final m in reader.add(data)) {
          try {
            _onPairMessage(ProtoMsg(m));
          } catch (_) {}
        }
      },
      onError: (Object e) => _pairFail(e),
      onDone: () {
        _pairFail(RemoteError('Телевизор закрыл подключение. Попробуй ещё раз.'));
        if (identical(_pair, sock)) _pair = null;
      },
      cancelOnError: true,
    );
    final wait = Completer<void>();
    _pairWait = wait;
    final request = ProtoWriter()
      ..string(1, 'atvremote')
      ..string(2, 'Пульт на телефоне');
    _sendPair(10, request);
    await wait.future.timeout(const Duration(seconds: 10));
    setState(ConnState.needCode, 'На экране телевизора появился код из 6 знаков. Введи его ниже.');
  }

  void _sendPair(int field, ProtoWriter inner) {
    final outer = ProtoWriter()
      ..int32(1, 2) // версия протокола
      ..int32(2, 200) // статус OK
      ..message(field, inner);
    try {
      _pair?.add(outer.delimited());
    } catch (_) {}
  }

  void _pairFail(Object e) {
    final w = _pairWait;
    if (w != null && !w.isCompleted) w.completeError(e);
  }

  ProtoWriter _encoding() => ProtoWriter()
    ..int32(1, 3) // HEXADECIMAL
    ..int32(2, 6); // 6 символов

  void _onPairMessage(ProtoMsg m) {
    final status = m.intOf(2);
    if (status != 200) {
      _pairFail(RemoteError(status == 402
          ? 'Неверный код. Попробуй ещё раз.'
          : 'Телевизор отказал в подключении (код $status).'));
      return;
    }
    if (m.has(11)) {
      final options = ProtoWriter()
        ..message(1, _encoding())
        ..int32(3, 1); // роль: ввод
      _sendPair(20, options);
    } else if (m.has(20)) {
      final config = ProtoWriter()
        ..message(1, _encoding())
        ..int32(2, 1);
      _sendPair(30, config);
    } else if (m.has(31) || m.has(41)) {
      final w = _pairWait;
      if (w != null && !w.isCompleted) w.complete();
    }
  }

  @override
  Future<void> submitCode(String raw) async {
    final code = raw.trim().toUpperCase();
    if (!RegExp(r'^[0-9A-F]{6}$').hasMatch(code)) {
      throw RemoteError('Код — это 6 знаков: цифры 0–9 и буквы A–F.');
    }
    final pair = _pair;
    final peer = pair?.peerCertificate;
    if (pair == null || peer == null) {
      setState(ConnState.idle);
      await connect();
      throw RemoteError('Код устарел. На экране появится новый — введи его.');
    }
    final client = rsaFromCertDer(pemToDer(_cert!.certPem));
    final server = rsaFromCertDer(peer.der);
    final digest = sha256.convert(<int>[
      ...client.modulus,
      ...client.exponent,
      ...server.modulus,
      ...server.exponent,
      ...hexToBytes(code.substring(2)),
    ]).bytes;
    if (digest[0] != int.parse(code.substring(0, 2), radix: 16)) {
      throw RemoteError('Неверный код. Проверь буквы и цифры.');
    }
    final wait = Completer<void>();
    _pairWait = wait;
    setState(ConnState.connecting, 'Проверяю код…');
    _sendPair(40, ProtoWriter()..bytes(1, digest));
    try {
      await wait.future.timeout(const Duration(seconds: 10));
    } catch (e) {
      setState(ConnState.needCode, 'Введи код с экрана телевизора.');
      throw e is RemoteError ? e : RemoteError('Не получилось. Попробуй ещё раз.');
    }
    device.extra['paired'] = '1';
    await Storage.instance.save();
    await _closePair();
    setState(ConnState.connecting, 'Готово! Подключаюсь…');
    try {
      await _connectRemote();
    } catch (e) {
      fail(netError(e));
    }
  }

  // ---------- Закрытие ----------

  Future<void> _closeRemote() async {
    final sub = _remoteSub;
    final s = _remote;
    _remoteSub = null;
    _remote = null;
    try {
      await sub?.cancel();
    } catch (_) {}
    try {
      s?.destroy();
    } catch (_) {}
  }

  Future<void> _closePair() async {
    final sub = _pairSub;
    final s = _pair;
    _pairSub = null;
    _pair = null;
    try {
      await sub?.cancel();
    } catch (_) {}
    try {
      s?.destroy();
    } catch (_) {}
  }

  @override
  void dispose() {
    super.dispose();
    _closeRemote();
    _closePair();
  }
}
