// Телефон притворяется Bluetooth-пультом/клавиатурой для телевизора.
import 'package:flutter/services.dart';

class BtDeviceInfo {
  final String name;
  final String address;
  final bool bonded;
  BtDeviceInfo(this.name, this.address, this.bonded);
}

class BtHid {
  BtHid._();
  static const MethodChannel _ch = MethodChannel('pult/bt');

  static Future<T?> _call<T>(String method, [Map<String, dynamic>? args]) async {
    try {
      return await _ch.invokeMethod<T>(method, args);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> supported() async => (await _call<bool>('supported')) ?? false;
  static Future<bool> enabled() async => (await _call<bool>('enabled')) ?? false;
  static Future<bool> hasPermissions() async => (await _call<bool>('hasPermissions')) ?? false;
  static Future<bool> requestPermissions() async => (await _call<bool>('requestPermissions')) ?? false;
  static Future<bool> start() async => (await _call<bool>('start')) ?? false;
  static Future<bool> scan() async => (await _call<bool>('scan')) ?? false;
  static Future<bool> discoverable() async => (await _call<bool>('discoverable')) ?? false;
  static Future<bool> connect(String address) async =>
      (await _call<bool>('connect', {'address': address})) ?? false;
  static Future<void> disconnect() async {
    await _call<bool>('disconnect');
  }

  /// "connected:Имя", "connecting", "ready" или "none".
  static Future<String> state() async => (await _call<String>('state')) ?? 'none';

  static Future<List<BtDeviceInfo>> devices() async {
    final raw = await _call<List<dynamic>>('devices');
    if (raw == null) return [];
    return [
      for (final e in raw)
        if (e is Map)
          BtDeviceInfo('${e['name']}', '${e['address']}', e['bonded'] == true),
    ];
  }

  static Future<bool> key(int code, {int mod = 0}) async =>
      (await _call<bool>('key', {'code': code, 'mod': mod})) ?? false;

  static Future<bool> consumer(int code) async => (await _call<bool>('consumer', {'code': code})) ?? false;

  /// Печатает латинский текст (буквы, цифры, пробел) на телевизоре.
  static Future<void> type(String text) async {
    for (final ch in text.split('')) {
      final k = _ascii(ch);
      if (k == null) continue;
      await key(k.$1, mod: k.$2);
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
  }

  static (int, int)? _ascii(String ch) {
    final c = ch.codeUnitAt(0);
    if (c >= 0x61 && c <= 0x7A) return (0x04 + c - 0x61, 0);
    if (c >= 0x41 && c <= 0x5A) return (0x04 + c - 0x41, 0x02);
    if (c >= 0x31 && c <= 0x39) return (0x1E + c - 0x31, 0);
    if (c == 0x30) return (0x27, 0);
    if (ch == ' ') return (0x2C, 0);
    if (ch == '.') return (0x37, 0);
    if (ch == ',') return (0x36, 0);
    if (ch == '-') return (0x2D, 0);
    if (ch == '!') return (0x1E, 0x02);
    if (ch == '?') return (0x38, 0x02);
    return null;
  }
}
