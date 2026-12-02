// Epson: управление через веб (порт 80) и «доктор» — объясняет простыми словами,
// почему проектор не подключается и что включить в его меню.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Веб-управление Epson (то же, что кнопки на странице проектора в браузере).
class EpsonWeb {
  EpsonWeb(this.ip, String savedPassword)
      : _creds = <(String, String)>{
          ('EPSONWEB', savedPassword),
          ('EPSONWEB', ''),
          ('EPSONWEB', 'admin'),
          ('EPSONREMOTE', savedPassword),
          ('EPSONREMOTE', ''),
          ('EPSONREMOTE', 'guest'),
        }.toList() {
    _client
      ..connectionTimeout = const Duration(seconds: 4)
      ..authenticate = _auth;
  }

  final String ip;
  final List<(String, String)> _creds;
  final HttpClient _client = HttpClient();
  int _credIndex = 0;

  Future<bool> _auth(Uri url, String scheme, String? realm) async {
    if (_credIndex >= _creds.length) return false;
    final (user, pass) = _creds[_credIndex++];
    final HttpClientCredentials c = scheme.toLowerCase() == 'digest'
        ? HttpClientDigestCredentials(user, pass)
        : HttpClientBasicCredentials(user, pass);
    _client.addCredentials(url, realm ?? '', c);
    return true;
  }

  Future<(int, String)> _get(String pathAndQuery) async {
    final uri = Uri.parse('http://$ip$pathAndQuery');
    final req = await _client.getUrl(uri).timeout(const Duration(seconds: 5));
    req.headers.set('Referer', 'http://$ip/cgi-bin/webconf');
    req.headers.set('X-Requested-With', 'XMLHttpRequest');
    final res = await req.close().timeout(const Duration(seconds: 8));
    final body = await res.transform(const Utf8Decoder(allowMalformed: true)).join().timeout(const Duration(seconds: 8));
    return (res.statusCode, body);
  }

  String? _reply(String body) {
    final m = RegExp(r'"reply"\s*:\s*"([^"]*)"').firstMatch(body);
    if (m != null) return m.group(1);
    final m2 = RegExp(r'=\s*([0-9A-Za-z]+)').firstMatch(body);
    return m2?.group(1);
  }

  /// Есть ли у проектора веб-управление.
  Future<bool> probe() async {
    try {
      final (code, body) = await _get('/cgi-bin/json_query?jsoncallback=PWR%3F');
      if (code == 200 && body.contains('reply')) return true;
      final (code2, body2) = await _get('/cgi-bin/webconf');
      final low = body2.toLowerCase();
      return code2 == 200 && (low.contains('epson') || low.contains('directsend'));
    } catch (_) {
      return false;
    }
  }

  /// Команда ESC/VP21 через веб («PWR ON», «KEY 3B», «PWR?»).
  Future<String> command(String cmd) async {
    final c = cmd.trim();
    final t = DateTime.now().millisecondsSinceEpoch;
    if (c.endsWith('?')) {
      final (code, body) = await _get('/cgi-bin/json_query?jsoncallback=${Uri.encodeQueryComponent(c)}&_=$t');
      if (code != 200) throw HttpException('HTTP $code');
      return '${c.substring(0, c.length - 1)}=${_reply(body) ?? ''}';
    }
    final sp = c.indexOf(' ');
    final q = sp < 0 ? 'KEY=${Uri.encodeQueryComponent(c)}' : '${c.substring(0, sp)}=${Uri.encodeQueryComponent(c.substring(sp + 1))}';
    final (code, _) = await _get('/cgi-bin/directsend?$q&_=$t');
    if (code == 200) return '';
    // Новые модели: Web API для включения/выключения.
    if (c == 'PWR ON' || c == 'PWR OFF') {
      final (code2, _) = await _get('/api/v01/contentmgr/remote/power/${c == 'PWR ON' ? 'on' : 'off'}');
      if (code2 >= 200 && code2 < 300) return '';
    }
    if (code == 401) throw HttpException('пароль');
    throw HttpException('HTTP $code');
  }

  void close() => _client.close(force: true);
}

/// Объясняет, почему не подключилось.
class EpsonDoctor {
  static Future<bool> _open(String ip, int port) async {
    try {
      final s = await Socket.connect(ip, port, timeout: const Duration(seconds: 3));
      s.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Проверяет порты: 3629 (ESC/VP.net), 4352 (PJLink), 80 (веб).
  static Future<({bool esc, bool pj, bool web})> ports(String ip) async {
    final r = await Future.wait([_open(ip, 3629), _open(ip, 4352), _open(ip, 80)]);
    return (esc: r[0], pj: r[1], web: r[2]);
  }

  static Future<String?> explain(String ip, {bool needPassword = false}) async {
    if (ip.isEmpty) return null;
    final p = await ports(ip);
    if (needPassword) {
      return 'Проектор просит пароль. Нажмите «Ввести пароль».\n'
          'Это «Пароль монитора» или пароль PJLink — они в меню проектора «Сеть».';
    }
    if (!p.esc && !p.pj && !p.web) {
      return 'Проектор не отвечает по сети. Проверьте:\n'
          '• телефон и проектор в одной сети Wi-Fi;\n'
          '• правильный IP-адрес (он в меню проектора «Сеть»);\n'
          '• если проектор выключен — в его меню «Расширенные» → «Режим ожидания» → «Связь вкл.».';
    }
    if (!p.esc && !p.pj) {
      return 'Проектор в сети, но управление командами выключено.\n'
          'В меню проектора: «Сеть» → «Настройки сети» → «Другое» (или «Управление проектором»):\n'
          '• «Связь команд» → «Совместимо»;\n'
          '• «PJLink» → «Вкл.».';
    }
    return null;
  }
}
