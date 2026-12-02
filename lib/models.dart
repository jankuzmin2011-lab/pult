import 'dart:convert';
import 'dart:isolate';

import 'package:shared_preferences/shared_preferences.dart';

import 'util/cert.dart';

enum DeviceType { androidTv, samsung, lg, projector, epson, nec, ir, bt, xiaomi, phone }

extension DeviceTypeText on DeviceType {
  String get title {
    switch (this) {
      case DeviceType.androidTv:
        return 'Xiaomi / Android TV / Google TV';
      case DeviceType.samsung:
        return 'Samsung (Smart TV)';
      case DeviceType.lg:
        return 'LG (webOS)';
      case DeviceType.projector:
        return 'Проектор (PJLink: HP, BenQ, Optoma…)';
      case DeviceType.epson:
        return 'Проектор Epson';
      case DeviceType.nec:
        return 'Проектор NEC';
      case DeviceType.ir:
        return 'ИК-пульт (инфракрасный)';
      case DeviceType.bt:
        return 'Bluetooth-пульт';
      case DeviceType.xiaomi:
        return 'Xiaomi TV / проектор (PatchWall)';
      case DeviceType.phone:
        return 'Телефон друга (приколы)';
    }
  }

  /// Типы, которые добавляются через поиск в Wi-Fi.
  static const List<DeviceType> wifiTypes = [
    DeviceType.xiaomi,
    DeviceType.androidTv,
    DeviceType.samsung,
    DeviceType.lg,
    DeviceType.epson,
    DeviceType.nec,
    DeviceType.projector,
  ];

  bool get isWifiProjector =>
      this == DeviceType.projector || this == DeviceType.epson || this == DeviceType.nec;
}

class Device {
  String id;
  String name;
  String ip;
  DeviceType type;
  Map<String, String> extra;

  Device({
    required this.id,
    required this.name,
    required this.ip,
    required this.type,
    Map<String, String>? extra,
  }) : extra = extra ?? <String, String>{};

  bool get paired => extra['paired'] == '1';

  /// Это проектор? (для ИК — по выбранному типу пульта)
  bool get isProjector => type.isWifiProjector || (type == DeviceType.ir && extra['irKind'] == 'projector');

  String get emoji {
    if (isProjector) return '📽️';
    switch (type) {
      case DeviceType.phone:
        return '📱';
      case DeviceType.ir:
        return '🔴';
      case DeviceType.bt:
        return '🔵';
      default:
        return '📺';
    }
  }

  String get via {
    switch (type) {
      case DeviceType.ir:
        return 'ИК';
      case DeviceType.bt:
        return 'Bluetooth';
      default:
        return 'Wi-Fi';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'ip': ip,
        'type': type.name,
        'extra': extra,
      };

  static Device fromJson(Map<String, dynamic> j) => Device(
        id: j['id'] as String,
        name: j['name'] as String,
        ip: j['ip'] as String,
        type: DeviceType.values.firstWhere(
          (t) => t.name == j['type'],
          orElse: () => DeviceType.androidTv,
        ),
        extra: (j['extra'] as Map? ?? {}).map((k, v) => MapEntry('$k', '$v')),
      );
}

/// Хранит список устройств и ключи в памяти телефона.
class Storage {
  Storage._();
  static final Storage instance = Storage._();

  late SharedPreferences _prefs;
  final List<Device> devices = <Device>[];

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs.getString('devices');
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List;
        devices
          ..clear()
          ..addAll(list.map((e) => Device.fromJson(e as Map<String, dynamic>)));
      } catch (_) {}
    }
  }

  Future<void> save() async {
    await _prefs.setString('devices', jsonEncode(devices.map((d) => d.toJson()).toList()));
  }

  Future<void> add(Device d) async {
    devices.add(d);
    await save();
  }

  Future<void> remove(Device d) async {
    devices.removeWhere((x) => x.id == d.id);
    await save();
  }

  /// Сертификат телефона для Android TV. Создаётся один раз.
  Future<ClientCert> clientCert() async {
    final c = _prefs.getString('atv_cert');
    final k = _prefs.getString('atv_key');
    if (c != null && k != null) return ClientCert(c, k);
    final cert = await Isolate.run(generateClientCert);
    await _prefs.setString('atv_cert', cert.certPem);
    await _prefs.setString('atv_key', cert.keyPem);
    return cert;
  }
}
