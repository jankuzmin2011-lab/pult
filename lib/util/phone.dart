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

  /// Открывает приложение по имени пакета (например, Epson iProjection).
  static Future<bool> openApp(String package) async {
    try {
      return (await _ch.invokeMethod<bool>('openApp', {'package': package})) ?? false;
    } catch (_) {
      return false;
    }
  }
}
