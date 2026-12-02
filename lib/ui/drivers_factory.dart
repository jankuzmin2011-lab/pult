import 'dart:async';

import '../drivers/android_tv.dart';
import '../drivers/bt_driver.dart';
import '../drivers/driver.dart';
import '../drivers/epson.dart';
import '../drivers/ir_driver.dart';
import '../drivers/lg.dart';
import '../drivers/nec.dart';
import '../drivers/phone_driver.dart';
import '../drivers/pjlink.dart';
import '../drivers/samsung.dart';
import '../drivers/xiaomi.dart';
import '../models.dart';

RemoteDriver createDriver(Device d) {
  switch (d.type) {
    case DeviceType.androidTv:
      return AndroidTvDriver(d);
    case DeviceType.samsung:
      return SamsungDriver(d);
    case DeviceType.lg:
      return LgDriver(d);
    case DeviceType.projector:
      return PjLinkDriver(d);
    case DeviceType.epson:
      return EpsonDriver(d);
    case DeviceType.nec:
      return NecDriver(d);
    case DeviceType.ir:
      return IrDriver(d);
    case DeviceType.bt:
      return BtDriver(d);
    case DeviceType.xiaomi:
      return XiaomiDriver(d);
    case DeviceType.phone:
      return PhoneDriver(d);
  }
}

/// Одно подключение на одно устройство на весь Пульт.
/// Проектор Epson пускает только одного «пульта» за раз — поэтому все экраны
/// берут общее подключение отсюда, а не создают своё.
class DriverPool {
  static final Map<String, _PoolEntry> _items = <String, _PoolEntry>{};

  static RemoteDriver acquire(Device d) {
    final e = _items[d.id];
    if (e != null && !e.driver.disposed) {
      e.refs++;
      e.closeTimer?.cancel();
      e.closeTimer = null;
      return e.driver;
    }
    final n = _PoolEntry(createDriver(d));
    _items[d.id] = n;
    return n.driver;
  }

  static void release(Device d) {
    final e = _items[d.id];
    if (e == null) return;
    e.refs--;
    if (e.refs > 0) return;
    e.closeTimer?.cancel();
    // Держим связь ещё немного — вдруг сразу вернёшься к пульту.
    e.closeTimer = Timer(const Duration(seconds: 25), () {
      if (e.refs <= 0) {
        e.driver.dispose();
        _items.remove(d.id);
      }
    });
  }

  /// Устройство удалили или поменяли — закрыть связь сразу.
  static void drop(Device d) {
    final e = _items.remove(d.id);
    e?.closeTimer?.cancel();
    e?.driver.dispose();
  }
}

class _PoolEntry {
  _PoolEntry(this.driver);
  final RemoteDriver driver;
  int refs = 1;
  Timer? closeTimer;
}
