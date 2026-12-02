// Телевизоры и проекторы Xiaomi на PatchWall (без Google): управление через порт 6095.
import 'dart:async';
import 'dart:io';

import 'driver.dart';

class XiaomiDriver extends RemoteDriver {
  XiaomiDriver(super.device);

  static const Map<RKey, String> _keys = {
    RKey.power: 'power',
    RKey.home: 'home',
    RKey.back: 'back',
    RKey.menu: 'menu',
    RKey.ok: 'enter',
    RKey.up: 'up',
    RKey.down: 'down',
    RKey.left: 'left',
    RKey.right: 'right',
    RKey.volUp: 'volumeup',
    RKey.volDown: 'volumedown',
  };

  @override
  Set<RKey> get supported => _keys.keys.toSet();

  Future<int> _get(String path) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final req = await client.getUrl(Uri.parse('http://${device.ip}:6095$path'));
      final res = await req.close().timeout(const Duration(seconds: 4));
      await res.drain<void>();
      return res.statusCode;
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> connect() async {
    setState(ConnState.connecting);
    try {
      final code = await _get('/request?action=isalive');
      if (code >= 400) {
        fail('Телевизор Xiaomi отвечает, но не даёт управлять. Попробуй ИК-пульт или Bluetooth.');
        return;
      }
      setState(ConnState.connected, 'Xiaomi на связи 📺');
    } catch (e) {
      fail(netError(e));
    }
  }

  @override
  Future<void> send(RKey key) async {
    final k = _keys[key];
    if (k == null) return;
    try {
      final code = await _get('/controller?action=keyevent&keycode=$k');
      if (code >= 400) {
        setState(ConnState.connected, '⚠️ Телевизор не принял кнопку. Попробуй ИК-пульт.');
      } else if (st != ConnState.connected) {
        setState(ConnState.connected, 'Xiaomi на связи 📺');
      }
    } catch (e) {
      fail(netError(e));
    }
  }
}
