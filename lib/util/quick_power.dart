// Кнопка питания без приложения: плитка в шторке уведомлений и виджет на рабочем столе.
// Приложение запоминает коды питания последнего открытого устройства,
// а Android шлёт их сам — даже когда «Пульт» закрыт.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../drivers/driver.dart';
import '../drivers/ir_driver.dart';
import '../ir/ir.dart';
import '../models.dart';

class QuickPower {
  QuickPower._();
  static const MethodChannel _ch = MethodChannel('pult/ir');

  /// Имя устройства, которое сейчас «сидит» на кнопке (или null).
  static final ValueNotifier<String?> device = ValueNotifier<String?>(null);

  static Future<void> load() async {
    try {
      device.value = await _ch.invokeMethod<String>('quickName');
    } catch (_) {}
  }

  /// Запомнить устройство для плитки и виджета.
  static Future<void> remember(Device d, RemoteDriver drv) async {
    if (drv is! IrDriver) return;
    try {
      if (!await drv.ensureConnected()) return;
      final codes = <Map<String, Object>>[];
      for (final s in drv.powerSignals()) {
        final b = IrBlaster.build(s, strong: true);
        if (b != null) codes.add({'freq': b.$1, 'pattern': b.$2});
      }
      if (codes.isEmpty) return;
      await _ch.invokeMethod<bool>('quickSet', {
        'name': d.name,
        'kind': d.isProjector ? 'projector' : 'tv',
        'codes': codes,
      });
      device.value = d.name;
    } catch (_) {}
  }

  /// Попросить систему добавить плитку в шторку (Android 13+). false — добавить вручную.
  static Future<bool> addTile() async {
    try {
      return await _ch.invokeMethod<bool>('addTile') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Попросить рабочий стол добавить виджет. false — добавить вручную.
  static Future<bool> addWidget() async {
    try {
      return await _ch.invokeMethod<bool>('addWidget') ?? false;
    } catch (_) {
      return false;
    }
  }
}
