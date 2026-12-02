// Телефон друга, на котором открыт режим «Принимать приколы».
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'driver.dart';

class PhoneDriver extends RemoteDriver {
  PhoneDriver(super.device);

  @override
  Set<RKey> get supported => const {};

  @override
  Future<void> connect() async {
    setState(ConnState.connecting);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final req = await client.getUrl(Uri.parse('http://${device.ip}:47800/hello'));
      final res = await req.close().timeout(const Duration(seconds: 4));
      final body = await res.transform(utf8.decoder).join();
      final j = jsonDecode(body);
      if (j is Map && j['app'] == 'pult') {
        setState(ConnState.connected, 'Телефон «${j['name']}» готов к приколам 😈');
      } else {
        fail('Это не телефон с Пультом.');
      }
    } catch (e) {
      fail('Телефон не отвечает. На телефоне друга открой Пульт → «📲 Принимать приколы». '
          'Оба телефона должны быть в одной Wi-Fi сети.');
    } finally {
      client.close(force: true);
    }
  }

  /// Отправить прикол: type = sound/pic/anim/text/vibrate/torch/flash/volume/stop.
  Future<bool> prank(String type, [String id = '']) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final req = await client.postUrl(Uri.parse('http://${device.ip}:47800/cmd'));
      final body = utf8.encode(jsonEncode({'type': type, 'id': id}));
      req.headers.contentType = ContentType.json;
      req.contentLength = body.length;
      req.add(body);
      final res = await req.close().timeout(const Duration(seconds: 4));
      await res.drain<void>();
      if (res.statusCode == 200) {
        if (st != ConnState.connected) setState(ConnState.connected, 'Телефон на связи 😈');
        return true;
      }
      return false;
    } catch (e) {
      fail('Телефон не отвечает. Проверь, что на нём открыто «📲 Принимать приколы».');
      return false;
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> send(RKey key) async {}
}
