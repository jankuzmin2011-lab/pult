// Боковые кнопки громкости телефона → громкость телевизора/проектора.
import 'package:flutter/services.dart';

class HwKeys {
  HwKeys._();
  static const MethodChannel _ch = MethodChannel('pult/keys');
  static void Function(int dir)? _on;
  static void Function()? _shake;
  static bool _init = false;

  /// on != null — ловить кнопки громкости (dir: +1 / −1); null — отпустить.
  static Future<void> volume(void Function(int dir)? on) async {
    _ensure();
    _on = on;
    try {
      await _ch.invokeMethod<bool>('volumeKeys', {'on': on != null});
    } catch (_) {}
  }

  /// Встряхивание телефона: on != null — слушать, null — перестать.
  static Future<void> shake(void Function()? on) async {
    _ensure();
    _shake = on;
    try {
      await _ch.invokeMethod<bool>('shake', {'on': on != null});
    } catch (_) {}
  }

  static void _ensure() {
    if (!_init) {
      _init = true;
      _ch.setMethodCallHandler((call) async {
        if (call.method == 'volume') _on?.call((call.arguments as num).toInt());
        if (call.method == 'shake') _shake?.call();
        return null;
      });
    }
  }
}
