// Samsung Smart TV (Tizen, примерно с 2016 года).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models.dart';
import '../util/wol.dart';
import 'driver.dart';

HttpClient _insecureClient() => HttpClient()
  ..connectionTimeout = const Duration(seconds: 6)
  ..badCertificateCallback = (X509Certificate c, String host, int port) => true;

/// Имя телевизора Samsung (для поиска). null — если это не Samsung.
Future<String?> samsungName(String ip) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  try {
    final req = await client.getUrl(Uri.parse('http://$ip:8001/api/v2/'));
    final res = await req.close().timeout(const Duration(seconds: 3));
    final body = await res.transform(utf8.decoder).join();
    final j = jsonDecode(body);
    final name = j['device']?['name'] ?? j['name'];
    return name is String ? name : null;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

class SamsungDriver extends RemoteDriver {
  SamsungDriver(super.device);

  static const Map<RKey, String> _keys = {
    RKey.power: 'KEY_POWER',
    RKey.up: 'KEY_UP',
    RKey.down: 'KEY_DOWN',
    RKey.left: 'KEY_LEFT',
    RKey.right: 'KEY_RIGHT',
    RKey.ok: 'KEY_ENTER',
    RKey.back: 'KEY_RETURN',
    RKey.home: 'KEY_HOME',
    RKey.menu: 'KEY_MENU',
    RKey.input: 'KEY_SOURCE',
    RKey.volUp: 'KEY_VOLUP',
    RKey.volDown: 'KEY_VOLDOWN',
    RKey.mute: 'KEY_MUTE',
    RKey.chUp: 'KEY_CHUP',
    RKey.chDown: 'KEY_CHDOWN',
    RKey.play: 'KEY_PLAY',
    RKey.pause: 'KEY_PAUSE',
    RKey.stop: 'KEY_STOP',
    RKey.rewind: 'KEY_REWIND',
    RKey.forward: 'KEY_FF',
  };

  WebSocket? _ws;

  @override
  Set<RKey> get supported => _keys.keys.toSet();

  Future<WebSocket> _open() async {
    final name = base64.encode(utf8.encode('Phone Remote'));
    final token = device.extra['token'];
    final secure = Uri(
      scheme: 'wss',
      host: device.ip,
      port: 8002,
      path: '/api/v2/channels/samsung.remote.control',
      queryParameters: {'name': name, if (token != null) 'token': token},
    );
    try {
      return await WebSocket.connect(secure.toString(), customClient: _insecureClient())
          .timeout(const Duration(seconds: 6));
    } catch (_) {
      // Старые модели (2016) — без шифрования.
      final plain = Uri(
        scheme: 'ws',
        host: device.ip,
        port: 8001,
        path: '/api/v2/channels/samsung.remote.control',
        queryParameters: {'name': name},
      );
      return await WebSocket.connect(plain.toString()).timeout(const Duration(seconds: 6));
    }
  }

  @override
  Future<void> connect() async {
    if (st == ConnState.connecting || st == ConnState.waitingApproval) return;
    setState(ConnState.connecting);
    await _close();
    try {
      final ws = await _open();
      _ws = ws;
      final done = Completer<void>();
      ws.listen(
        (dynamic data) {
          if (data is! String) return;
          dynamic j;
          try {
            j = jsonDecode(data);
          } catch (_) {
            return;
          }
          if (j is! Map) return;
          final ev = j['event'];
          if (ev == 'ms.channel.connect') {
            final d = j['data'];
            final t = d is Map ? d['token'] : null;
            if (t != null) {
              device.extra['token'] = '$t';
              Storage.instance.save();
            }
            if (!done.isCompleted) done.complete();
          } else if (ev == 'ms.channel.unauthorized') {
            if (!done.isCompleted) {
              done.completeError(RemoteError(
                  'Телевизор не разрешил подключение. Нажми «Подключиться» и выбери «Разрешить» на экране телевизора.'));
            }
          } else if (ev == 'ms.channel.timeOut') {
            if (!done.isCompleted) {
              done.completeError(RemoteError('Время ожидания вышло. Нажми «Подключиться» ещё раз.'));
            }
          }
        },
        onDone: () {
          if (!done.isCompleted) {
            done.completeError(RemoteError('Телевизор закрыл подключение. Попробуй ещё раз.'));
          }
          _lost(ws);
        },
        onError: (Object e) {
          if (!done.isCompleted) done.completeError(e);
        },
        cancelOnError: true,
      );
      if (device.extra['token'] == null) {
        setState(ConnState.waitingApproval, 'Посмотри на телевизор и нажми «Разрешить».');
      }
      await done.future.timeout(const Duration(seconds: 40));
      setState(ConnState.connected);
      unawaited(_fetchMac());
    } catch (e) {
      fail(netError(e));
    }
  }

  void _lost(WebSocket ws) {
    if (!identical(_ws, ws)) return;
    _ws = null;
    if (!disposed && st == ConnState.connected) {
      setState(ConnState.idle, 'Связь потеряна. Нажми любую кнопку — подключусь снова.');
    }
  }

  Future<void> _fetchMac() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await client.getUrl(Uri.parse('http://${device.ip}:8001/api/v2/'));
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      final j = jsonDecode(body);
      final mac = j['device']?['wifiMac'];
      if (mac is String && mac.contains(':')) {
        device.extra['mac'] = mac;
        await Storage.instance.save();
      }
    } catch (_) {
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> send(RKey key) async {
    if (!await ensureConnected()) {
      final mac = device.extra['mac'];
      if (key == RKey.power && mac != null) {
        await wakeOnLan(mac, device.ip);
        setState(ConnState.idle, 'Включаю телевизор… Подожди 10–15 секунд и нажми любую кнопку.');
      }
      return;
    }
    final k = _keys[key];
    if (k == null) return;
    _ws?.add(jsonEncode({
      'method': 'ms.remote.control',
      'params': {
        'Cmd': 'Click',
        'DataOfCmd': k,
        'Option': 'false',
        'TypeOfRemote': 'SendRemoteKey',
      },
    }));
  }

  Future<void> _emitApp(String appId, String type, [String meta = '']) async {
    if (!await ensureConnected()) return;
    _ws?.add(jsonEncode({
      'method': 'ms.channel.emit',
      'params': {
        'event': 'ed.apps.launch',
        'to': 'host',
        'data': {'action_type': type, 'appId': appId, 'metaTag': meta},
      },
    }));
  }

  @override
  List<ExtraAction> get extras => [
        ExtraAction('▶️', 'Открыть YouTube', (_) => _emitApp('111299001912', 'DEEP_LINK')),
        ExtraAction('🎬', 'Открыть Netflix', (_) => _emitApp('3201907018807', 'DEEP_LINK')),
        ExtraAction('🌐', 'Открыть сайт на телевизоре', (t) {
          final url = t.startsWith('http') ? t : 'https://$t';
          return _emitApp('org.tizen.browser', 'NATIVE_LAUNCH', url);
        }, askText: 'Адрес сайта, например: google.com'),
      ];

  Future<void> _close() async {
    final ws = _ws;
    _ws = null;
    if (ws != null) {
      unawaited(ws.close().catchError((Object _) => null));
    }
  }

  @override
  void dispose() {
    super.dispose();
    _close();
  }
}
