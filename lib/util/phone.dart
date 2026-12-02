// Функции телефона: экран не гаснет, открыть трансляцию экрана, открыть приложение.
import 'package:flutter/services.dart';

class Phone {
  Phone._();
  static const MethodChannel _ch = MethodChannel('pult/screen');

  static Future<void> keepScreenOn(bool on) async {
    try {
      await _ch.invokeMethod<bool>('keepOn', {'on': on});
    } catch (_) {}
  }

  /// Открывает настройки «Трансляция экрана» (Miracast / Screen Mirroring).
  static Future<bool> openCastSettings() async {
    try {
      return (await _ch.invokeMethod<bool>('openCast')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> vibrate(int ms) async {
    try {
      await _ch.invokeMethod<bool>('vibrate', {'ms': ms});
    } catch (_) {}
  }

  static Future<bool> torch(bool on) async {
    try {
      return (await _ch.invokeMethod<bool>('torch', {'on': on})) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> mediaVolume(int percent) async {
    try {
      await _ch.invokeMethod<bool>('mediaVolume', {'percent': percent});
    } catch (_) {}
  }

  /// Открывает приложение по имени пакета (например, Epson iProjection).
  static Future<bool> openApp(String package, {String match = ''}) async {
    try {
      return (await _ch.invokeMethod<bool>('openApp', {'package': package, 'match': match})) ?? false;
    } catch (_) {
      return false;
    }
  }
}
