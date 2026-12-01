// Chromecast: показывает картинку на телевизоре/проекторе со встроенным Chromecast
// (Xiaomi TV, Google TV, проекторы на Android TV, приставки Chromecast).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../drivers/driver.dart';
import '../util/protobuf.dart';

const String _nsConnection = 'urn:x-cast:com.google.cast.tp.connection';
const String _nsHeartbeat = 'urn:x-cast:com.google.cast.tp.heartbeat';
const String _nsReceiver = 'urn:x-cast:com.google.cast.receiver';
const String _nsMedia = 'urn:x-cast:com.google.cast.media';
const String _defaultMediaReceiver = 'CC1AD845';

/// Имя устройства Chromecast (если удастся узнать).
Future<String?> castName(String ip) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
  try {
    final req = await client.getUrl(Uri.parse('http://$ip:8008/setup/eureka_info?params=name'));
    final res = await req.close().timeout(const Duration(seconds: 3));
    final body = await res.transform(utf8.decoder).join();
    final j = jsonDecode(body);
    final n = j is Map ? j['name'] : null;
    return n is String && n.isNotEmpty ? n : null;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

class CastSession {
  CastSession(this.ip);

  final String ip;
  SecureSocket? _socket;
  StreamSubscription<Uint8List>? _sub;
  Timer? _ping;
  final List<int> _buf = <int>[];
  int _requestId = 1;
  String? _transportId;
  String? _sessionId;
  Completer<void>? _launched;
  Completer<void>? _loaded;
  bool _transportConnected = false;

  bool get isOpen => _socket != null;

  Future<void> _connect() async {
    if (_socket != null) return;
    final s = await SecureSocket.connect(
      ip,
      8009,
      onBadCertificate: (_) => true,
      timeout: const Duration(seconds: 5),
    );
    _socket = s;
    _sub = s.listen(_onData, onDone: _onClosed, onError: (Object _) => _onClosed(), cancelOnError: true);
    _send('receiver-0', _nsConnection, {'type': 'CONNECT'});
    _ping = Timer.periodic(const Duration(seconds: 5), (_) {
      _send('receiver-0', _nsHeartbeat, {'type': 'PING'});
    });
  }

  void _onClosed() {
    _ping?.cancel();
    _ping = null;
    _socket = null;
    _transportId = null;
    _transportConnected = false;
    final l = _launched;
    if (l != null && !l.isCompleted) l.completeError(RemoteError('Экран закрыл соединение.'));
    final m = _loaded;
    if (m != null && !m.isCompleted) m.completeError(RemoteError('Экран закрыл соединение.'));
  }

  void _send(String destination, String namespace, Map<String, dynamic> payload) {
    final w = ProtoWriter()
      ..int32(1, 0) // CASTV2_1_0
      ..string(2, 'sender-0')
      ..string(3, destination)
      ..string(4, namespace)
      ..int32(5, 0) // STRING
      ..string(6, jsonEncode(payload));
    final body = w.toBytes();
    final len = body.length;
    try {
      _socket?.add(<int>[(len >> 24) & 0xFF, (len >> 16) & 0xFF, (len >> 8) & 0xFF, len & 0xFF, ...body]);
    } catch (_) {}
  }

  void _onData(Uint8List data) {
    _buf.addAll(data);
    while (_buf.length >= 4) {
      final len = (_buf[0] << 24) | (_buf[1] << 16) | (_buf[2] << 8) | _buf[3];
      if (_buf.length < 4 + len) break;
      final msg = Uint8List.fromList(_buf.sublist(4, 4 + len));
      _buf.removeRange(0, 4 + len);
      try {
        _onMessage(ProtoMsg(msg));
      } catch (_) {}
    }
  }

  void _onMessage(ProtoMsg m) {
    final source = m.str(2);
    final ns = m.str(4);
    final dynamic j = jsonDecode(m.str(6));
    if (j is! Map) return;
    final type = j['type'];
    if (ns == _nsHeartbeat && type == 'PING') {
      _send(source, _nsHeartbeat, {'type': 'PONG'});
      return;
    }
    if (ns == _nsReceiver && type == 'RECEIVER_STATUS') {
      final status = j['status'];
      final apps = status is Map ? status['applications'] : null;
      if (apps is List) {
        for (final a in apps) {
          if (a is Map && a['appId'] == _defaultMediaReceiver) {
            final t = a['transportId'];
            if (t is String) {
              if (t != _transportId) _transportConnected = false;
              _transportId = t;
              _sessionId = a['sessionId'] as String?;
              final l = _launched;
              if (l != null && !l.isCompleted) l.complete();
            }
          }
        }
      }
      return;
    }
    if (ns == _nsReceiver && (type == 'LAUNCH_ERROR' || type == 'INVALID_REQUEST')) {
      final l = _launched;
      if (l != null && !l.isCompleted) {
        l.completeError(RemoteError('Экран не смог открыть показ картинок.'));
      }
      return;
    }
    if (ns == _nsMedia) {
      final l = _loaded;
      if (l == null || l.isCompleted) return;
      if (type == 'MEDIA_STATUS') {
        l.complete();
      } else if (type == 'LOAD_FAILED' || type == 'LOAD_CANCELLED' || type == 'INVALID_REQUEST') {
        l.completeError(RemoteError('Экран не смог открыть картинку.'));
      }
    }
  }

  /// Показать картинку (или видео) по ссылке.
  Future<void> show(String url, String contentType) async {
    await _connect();
    if (_transportId == null) {
      final l = Completer<void>();
      _launched = l;
      _send('receiver-0', _nsReceiver, {
        'type': 'LAUNCH',
        'appId': _defaultMediaReceiver,
        'requestId': _requestId++,
      });
      await l.future.timeout(const Duration(seconds: 20));
    }
    final t = _transportId!;
    if (!_transportConnected) {
      _send(t, _nsConnection, {'type': 'CONNECT'});
      _transportConnected = true;
    }
    final loaded = Completer<void>();
    _loaded = loaded;
    _send(t, _nsMedia, {
      'type': 'LOAD',
      'requestId': _requestId++,
      'autoplay': true,
      'media': {
        'contentId': url,
        'contentType': contentType,
        'streamType': 'BUFFERED',
        'metadata': {
          'metadataType': contentType.startsWith('image') ? 4 : (contentType.startsWith('audio') ? 3 : 0),
          'title': 'Пульт',
        },
      },
    });
    try {
      await loaded.future.timeout(const Duration(seconds: 12));
    } on TimeoutException {
      // Некоторые экраны не присылают статус — считаем, что показали.
    }
  }

  /// Убрать картинку с экрана.
  Future<void> stop() async {
    final sid = _sessionId;
    if (_socket == null || sid == null) return;
    _send('receiver-0', _nsReceiver, {'type': 'STOP', 'sessionId': sid, 'requestId': _requestId++});
    _transportId = null;
    _sessionId = null;
    _transportConnected = false;
  }

  void close() {
    _ping?.cancel();
    _ping = null;
    final sub = _sub;
    final s = _socket;
    _sub = null;
    _socket = null;
    sub?.cancel();
    s?.destroy();
  }
}
