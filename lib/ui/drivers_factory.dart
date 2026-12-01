import '../drivers/android_tv.dart';
import '../drivers/bt_driver.dart';
import '../drivers/driver.dart';
import '../drivers/epson.dart';
import '../drivers/ir_driver.dart';
import '../drivers/lg.dart';
import '../drivers/nec.dart';
import '../drivers/pjlink.dart';
import '../drivers/samsung.dart';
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
  }
}
