// Маленький веб-сервер на телефоне: отдаёт картинку телевизору по Wi-Fi.
import 'dart:io';
import 'dart:typed_data';

class _Media {
  final Uint8List bytes;
  final String type;
  _Media(this.bytes, this.type);
}

class MediaServer {
  MediaServer._();
  static final MediaServer instance = MediaServer._();

  HttpServer? _server;
  final Map<String, _Media> _files = <String, _Media>{};
  final List<String> _order = <String>[];
  int _n = 0;

  Future<HttpServer> _start() async {
    final existing = _server;
    if (existing != null) return existing;
    final s = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    s.listen((req) {
      _handle(req);
    });
    _server = s;
    return s;
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    try {
      final name = req.uri.pathSegments.isEmpty ? '' : req.uri.pathSegments.last;
      final m = _files[name];
      if (m == null) {
        res.statusCode = HttpStatus.notFound;
      } else {
        res.headers.set(HttpHeaders.contentTypeHeader, m.type);
        res.headers.set('Access-Control-Allow-Origin', '*');
        res.headers.set('transferMode.dlna.org', 'Interactive');
        res.headers.set('contentFeatures.dlna.org', 'DLNA.ORG_OP=01;DLNA.ORG_FLAGS=00F00000000000000000000000000000');
        res.contentLength = m.bytes.length;
        if (req.method != 'HEAD') res.add(m.bytes);
      }
    } catch (_) {}
    try {
      await res.close();
    } catch (_) {}
  }

  /// Адрес телефона в той же сети, что и [targetIp].
  Future<String> _myIp(String targetIp) async {
    final ifs = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
    final prefix = targetIp.substring(0, targetIp.lastIndexOf('.') + 1);
    String? any;
    for (final i in ifs) {
      for (final a in i.addresses) {
        if (a.address.startsWith(prefix)) return a.address;
        if (a.address.startsWith('192.168.') || a.address.startsWith('10.') || a.address.startsWith('172.')) {
          any ??= a.address;
        }
      }
    }
    if (any != null) return any;
    throw Exception('Телефон не подключён к Wi-Fi.');
  }

  /// Выкладывает файл и возвращает ссылку, по которой его заберёт телевизор.
  Future<String> publish(Uint8List bytes, String type, String targetIp) async {
    final s = await _start();
    final ext = type.endsWith('png') ? 'png' : (type.endsWith('jpeg') ? 'jpg' : (type.endsWith('wav') ? 'wav' : 'bin'));
    final name = 'pult_${DateTime.now().millisecondsSinceEpoch}_${_n++}.$ext';
    _files[name] = _Media(bytes, type);
    _order.add(name);
    while (_order.length > 4) {
      _files.remove(_order.removeAt(0));
    }
    final ip = await _myIp(targetIp);
    return 'http://$ip:${s.port}/$name';
  }
}
