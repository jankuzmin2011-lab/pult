// LG Smart TV (webOS).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models.dart';
import '../util/wol.dart';
import 'driver.dart';

const String _signature = 'eyJhbGdvcml0aG0iOiJSU0EtU0hBMjU2Iiwia2V5SWQiOiJ0ZXN0LXNpZ25pbm'
    'ctY2VydCIsInNpZ25hdHVyZVZlcnNpb24iOjF9.hrVRgjCwXVvE2OOSpDZ58hR'
    '+59aFNwYDyjQgKk3auukd7pcegmE2CzPCa0bJ0ZsRAcKkCTJrWo5iDzNhMBWRy'
    'aMOv5zWSrthlf7G128qvIlpMT0YNY+n/FaOHE73uLrS/g7swl3/qH/BGFG2Hu4'
    'RlL48eb3lLKqTt2xKHdCs6Cd4RMfJPYnzgvI4BNrFUKsjkcu+WD4OO2A27Pq1n'
    '50cMchmcaXadJhGrOqH5YmHdOCj5NSHzJYrsW0HPlpuAx/ECMeIZYDh6RMqaFM'
    '2DXzdKX9NmmyqzJ3o/0lkk/N97gfVRLW5hA29yeAwaCViZNCP8iC9aO0q9fQoj'
    'oa7NQnAtw==';

const List<String> _permissions = [
  'LAUNCH', 'LAUNCH_WEBAPP', 'APP_TO_APP', 'CLOSE', 'TEST_OPEN', 'TEST_PROTECTED',
  'CONTROL_AUDIO', 'CONTROL_DISPLAY', 'CONTROL_INPUT_JOYSTICK',
  'CONTROL_INPUT_MEDIA_RECORDING', 'CONTROL_INPUT_MEDIA_PLAYBACK', 'CONTROL_INPUT_TV',
  'CONTROL_POWER', 'CONTROL_TV_SCREEN', 'READ_APP_STATUS', 'READ_CURRENT_CHANNEL',
  'READ_INPUT_DEVICE_LIST', 'READ_NETWORK_STATE', 'READ_RUNNING_APPS', 'READ_TV_CHANNEL_LIST',
  'WRITE_NOTIFICATION_TOAST', 'READ_POWER_STATE', 'READ_COUNTRY_INFO', 'CONTROL_INPUT_TEXT',
  'CONTROL_MOUSE_AND_KEYBOARD', 'READ_INSTALLED_APPS', 'READ_SETTINGS',
];

const List<String> _signedPermissions = [
  'TEST_SECURE', 'CONTROL_INPUT_TEXT', 'CONTROL_MOUSE_AND_KEYBOARD', 'READ_INSTALLED_APPS',
  'READ_LGE_SDX', 'READ_NOTIFICATIONS', 'SEARCH', 'WRITE_SETTINGS', 'WRITE_NOTIFICATION_ALERT',
  'CONTROL_POWER', 'READ_CURRENT_CHANNEL', 'READ_RUNNING_APPS', 'READ_UPDATE_INFO',
  'UPDATE_FROM_REMOTE_APP', 'READ_LGE_TV_INPUT_EVENTS', 'READ_TV_CURRENT_TIME',
];

Map<String, dynamic> _manifest({required bool signed}) {
  if (!signed) {
    // Новые прошивки не принимают подпись — отправляем без неё.
    final all = <String>{..._permissions, ..._signedPermissions}.toList()..sort();
    return {'appVersion': '1.1', 'manifestVersion': 1, 'permissions': all};
  }
  return {
    'appVersion': '1.1',
    'manifestVersion': 1,
    'permissions': _permissions,
    'signatures': [
      {'signature': _signature, 'signatureVersion': 1}
    ],
    'signed': {
      'appId': 'com.lge.test',
      'created': '20140509',
      'localizedAppNames': {'': 'LG Remote App', 'ko-KR': '리모컨 앱', 'zxx-XX': 'ЛГ Rэмotэ AПП'},
      'localizedVendorNames': {'': 'LG Electronics'},
      'permissions': _signedPermissions,
      'serial': '2f930e2d2cfe083771f68e4fe7bb07',
      'vendorId': 'com.lge',
    },
  };
}

HttpClient _insecureClient() => HttpClient()
  ..connectionTimeout = const Duration(seconds: 6)
  ..badCertificateCallback = (X509Certificate c, String host, int port) => true;

class LgDriver extends RemoteDriver {
  LgDriver(super.device);

  static const Map<RKey, String> _buttons = {
    RKey.up: 'UP',
    RKey.down: 'DOWN',
    RKey.left: 'LEFT',
    RKey.right: 'RIGHT',
    RKey.ok: 'ENTER',
    RKey.back: 'BACK',
    RKey.home: 'HOME',
    RKey.menu: 'MENU',
    RKey.settings: 'QMENU',
    RKey.volUp: 'VOLUMEUP',
    RKey.volDown: 'VOLUMEDOWN',
    RKey.mute: 'MUTE',
    RKey.chUp: 'CHANNELUP',
    RKey.chDown: 'CHANNELDOWN',
    RKey.play: 'PLAY',
    RKey.pause: 'PAUSE',
    RKey.stop: 'STOP',
    RKey.rewind: 'REWIND',
    RKey.forward: 'FASTFORWARD',
    RKey.netflix: 'NETFLIX',
  };

  WebSocket? _ws;
  WebSocket? _input;
  int _nextId = 1;
  final Map<String, Completer<Map<String, dynamic>>> _pending = {};
  Completer<void>? _registered;

  @override
  Set<RKey> get supported => {..._buttons.keys, RKey.power, RKey.youtube};

  Future<WebSocket> _open() async {
    try {
      return await WebSocket.connect('wss://${device.ip}:3001', customClient: _insecureClient())
          .timeout(const Duration(seconds: 6));
    } catch (_) {
      return await WebSocket.connect('ws://${device.ip}:3000').timeout(const Duration(seconds: 6));
    }
  }

  @override
  Future<void> connect() async {
    if (st == ConnState.connecting || st == ConnState.waitingApproval) return;
    setState(ConnState.connecting);
    _close();
    try {
      final ws = await _open();
      _ws = ws;
      ws.listen(
        _onMessage,
        onDone: () => _lost(ws),
        onError: (Object e) => _lost(ws),
        cancelOnError: true,
      );
      final reg = Completer<void>();
      _registered = reg;
      _sendRegister();
      await reg.future.timeout(const Duration(seconds: 60));

      final sock = await _request('ssap://com.webos.service.networkinput/getPointerInputSocket');
      final path = sock['socketPath'];
      if (path is! String) throw RemoteError('Телевизор не дал доступ к кнопкам.');
      final input = await WebSocket.connect(path, customClient: _insecureClient())
          .timeout(const Duration(seconds: 6));
      _input = input;
      input.listen((dynamic _) {}, onDone: () {
        if (identical(_input, input)) _input = null;
      }, onError: (Object _) {}, cancelOnError: true);
      setState(ConnState.connected);
      unawaited(_fetchMac());
    } catch (e) {
      fail(netError(e));
    }
  }

  void _sendRegister() {
    final payload = <String, dynamic>{
      'forcePairing': false,
      'pairingType': 'PROMPT',
      'manifest': _manifest(signed: device.extra['lgUnsigned'] != '1'),
    };
    final key = device.extra['clientKey'];
    if (key != null) payload['client-key'] = key;
    _ws?.add(jsonEncode({'type': 'register', 'id': 'register_0', 'payload': payload}));
  }

  void _onMessage(dynamic data) {
    if (data is! String) return;
    dynamic j;
    try {
      j = jsonDecode(data);
    } catch (_) {
      return;
    }
    if (j is! Map) return;
    final id = '${j['id']}';
    final type = j['type'];
    final rawPayload = j['payload'];
    final payload = rawPayload is Map ? Map<String, dynamic>.from(rawPayload) : <String, dynamic>{};

    if (id == 'register_0') {
      final reg = _registered;
      if (type == 'error') {
        if (device.extra['lgUnsigned'] != '1') {
          device.extra['lgUnsigned'] = '1';
          Storage.instance.save();
          _sendRegister();
          return;
        }
        device.extra.remove('lgUnsigned');
        device.extra.remove('clientKey');
        Storage.instance.save();
        if (reg != null && !reg.isCompleted) {
          reg.completeError(RemoteError('Телевизор не разрешил подключение. Попробуй ещё раз и нажми «Да».'));
        }
        return;
      }
      if (type == 'registered') {
        final key = payload['client-key'];
        if (key != null) {
          device.extra['clientKey'] = '$key';
          Storage.instance.save();
        }
        if (reg != null && !reg.isCompleted) reg.complete();
        return;
      }
      if (payload['pairingType'] == 'PROMPT') {
        setState(ConnState.waitingApproval, 'Посмотри на телевизор и нажми «Да» / «Разрешить».');
      }
      return;
    }

    final c = _pending.remove(id);
    if (c == null || c.isCompleted) return;
    if (type == 'error') {
      c.completeError(RemoteError('Телевизор ответил ошибкой: ${j['error']}'));
    } else {
      c.complete(payload);
    }
  }

  Future<Map<String, dynamic>> _request(String uri, [Map<String, dynamic>? payload]) {
    final id = 'req_${_nextId++}';
    final c = Completer<Map<String, dynamic>>();
    _pending[id] = c;
    _ws?.add(jsonEncode({'id': id, 'type': 'request', 'uri': uri, 'payload': payload ?? <String, dynamic>{}}));
    return c.future.timeout(const Duration(seconds: 8), onTimeout: () {
      _pending.remove(id);
      throw TimeoutException('LG');
    });
  }

  void _lost(WebSocket ws) {
    if (!identical(_ws, ws)) return;
    _ws = null;
    final reg = _registered;
    if (reg != null && !reg.isCompleted) {
      reg.completeError(RemoteError('Телевизор закрыл подключение. Попробуй ещё раз.'));
    }
    if (!disposed && st == ConnState.connected) {
      setState(ConnState.idle, 'Связь потеряна. Нажми любую кнопку — подключусь снова.');
    }
  }

  Future<void> _fetchMac() async {
    try {
      final info = await _request('ssap://com.webos.service.connectionmanager/getinfo');
      for (final k in ['wiredInfo', 'wifiInfo']) {
        final part = info[k];
        final mac = part is Map ? part['macAddress'] : null;
        if (mac is String && mac.contains(':')) {
          device.extra['mac'] = mac;
          await Storage.instance.save();
          return;
        }
      }
    } catch (_) {}
  }

  @override
  Future<void> send(RKey key) async {
    if (!await ensureConnected()) {
      final mac = device.extra['mac'];
      if (key == RKey.power && mac != null) {
        await wakeOnLan(mac, device.ip);
        setState(ConnState.idle,
            'Включаю телевизор… Подожди 10–15 секунд и нажми любую кнопку. Если не включился — в настройках телевизора включи «Включение по Wi-Fi» (Mobile TV On).');
      }
      return;
    }
    try {
      if (key == RKey.power) {
        await _request('ssap://system/turnOff');
        return;
      }
      if (key == RKey.youtube) {
        await _request('ssap://system.launcher/launch', {'id': 'youtube.leanback.v4'});
        return;
      }
      final b = _buttons[key];
      if (b == null) return;
      final input = _input;
      if (input == null) {
        setState(ConnState.idle);
        await connect();
        _input?.add('type:button\nname:$b\n\n');
        return;
      }
      input.add('type:button\nname:$b\n\n');
    } catch (e) {
      fail(netError(e));
    }
  }

  Future<void> _safe(Future<void> Function() f, String ok) async {
    if (!await ensureConnected()) return;
    try {
      await f();
      setState(ConnState.connected, ok);
    } catch (e) {
      setState(ConnState.connected, '⚠️ Телевизор не выполнил команду.');
    }
  }

  @override
  List<ExtraAction> get extras => [
        ExtraAction('💬', 'Сообщение на экран телевизора', (t) {
          return _safe(() => _request('ssap://system.notifications/createToast', {'message': t}),
              'Сообщение отправлено 💬');
        }, askText: 'Текст сообщения, например: Ужин готов! 🍕'),
        ExtraAction('🌑', 'Выключить экран (звук играет)', (_) {
          return _safe(() async {
            try {
              await _request('ssap://com.webos.service.tvpower/power/turnOffScreen', {'standbyMode': 'active'});
            } catch (_) {
              await _request('ssap://com.webos.service.tv.power/turnOffScreen');
            }
          }, 'Экран выключен 🌑');
        }),
        ExtraAction('🌕', 'Включить экран обратно', (_) {
          return _safe(() async {
            try {
              await _request('ssap://com.webos.service.tvpower/power/turnOnScreen', {'standbyMode': 'active'});
            } catch (_) {
              await _request('ssap://com.webos.service.tv.power/turnOnScreen');
            }
          }, 'Экран включён 🌕');
        }),
        ExtraAction('🌐', 'Открыть сайт на телевизоре', (t) {
          final url = t.startsWith('http') ? t : 'https://$t';
          return _safe(() => _request('ssap://system.launcher/open', {'target': url}), 'Открываю сайт 🌐');
        }, askText: 'Адрес сайта, например: google.com'),
        ExtraAction('🔉', 'Громкость 5', (_) {
          return _safe(() => _request('ssap://audio/setVolume', {'volume': 5}), 'Громкость 5');
        }),
        ExtraAction('📢', 'Громкость 30', (_) {
          return _safe(() => _request('ssap://audio/setVolume', {'volume': 30}), 'Громкость 30');
        }),
      ];

  void _close() {
    final ws = _ws;
    final input = _input;
    _ws = null;
    _input = null;
    if (ws != null) unawaited(ws.close().catchError((Object _) => null));
    if (input != null) unawaited(input.close().catchError((Object _) => null));
  }

  @override
  void dispose() {
    super.dispose();
    _close();
  }
}
