import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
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
class HistoryItem {
  final String emoji;
  final String text;
  final DateTime time;
  HistoryItem(this.emoji, this.text, this.time);

  Map<String, dynamic> toJson() => {'e': emoji, 't': text, 'at': time.millisecondsSinceEpoch};

  static HistoryItem fromJson(Map<String, dynamic> j) => HistoryItem(
        '${j['e'] ?? '•'}',
        '${j['t'] ?? ''}',
        DateTime.fromMillisecondsSinceEpoch((j['at'] as num?)?.toInt() ?? 0),
      );
}

class Storage {
  Storage._();
  static final Storage instance = Storage._();

  late SharedPreferences _prefs;
  final List<Device> devices = <Device>[];

  /// Последние действия (как «история операций» в банке).
  final ValueNotifier<List<HistoryItem>> history = ValueNotifier<List<HistoryItem>>(const []);

  /// Избранные приколы (названия).
  final ValueNotifier<Set<String>> favorites = ValueNotifier<Set<String>>(const {});

  bool get haptics => _prefs.getBool('haptics') ?? true;
  set haptics(bool v) => _prefs.setBool('haptics', v);

  /// Экономия батареи: меньше кадров в анимациях.
  bool get saver => _prefs.getBool('saver') ?? false;
  set saver(bool v) => _prefs.setBool('saver', v);

  /// Стиль: 0 — фирменный (обои как иконка), 1 — строгий, 2 — хакер.
  int get style => _prefs.getInt('style') ?? 0;
  set style(int v) => _prefs.setInt('style', v);

  /// Тема: 0 — как в системе, 1 — светлая, 2 — тёмная.
  int get themeMode => _prefs.getInt('theme') ?? 0;
  set themeMode(int v) => _prefs.setInt('theme', v);

  /// 0 — живое стекло, 1 — простое, 2 — без стекла.
  int get glassMode => _prefs.getInt('glass') ?? 0;
  set glassMode(int v) => _prefs.setInt('glass', v);

  /// Форма интерфейса: 0 — круглая, 1 — обычная, 2 — квадратная, 3 — острая.
  int get shape => _prefs.getInt('shape') ?? 1;
  set shape(int v) => _prefs.setInt('shape', v);

  /// Цвет акцента (0 — без цвета: белый/чёрный).
  int get accent => _prefs.getInt('accent') ?? 0;
  set accent(int v) => _prefs.setInt('accent', v);

  /// Анимации: 0 — плавные, 1 — быстрые, 2 — выключены.
  int get motion => _prefs.getInt('motion') ?? 0;
  set motion(int v) => _prefs.setInt('motion', v);

  /// «Дальний луч»: ИК-сигнал повторяется (дальше и надёжнее).
  bool get irBoost => _prefs.getBool('irBoost') ?? true;
  set irBoost(bool v) => _prefs.setBool('irBoost', v);

  /// Громкость техники боковыми кнопками телефона (пока открыт пульт).
  bool get volumeKeys => _prefs.getBool('volKeys') ?? true;
  set volumeKeys(bool v) => _prefs.setBool('volKeys', v);

  /// Секретная вкладка открыта кодом на крестовине.
  bool get secretUnlocked => _prefs.getBool('secret') ?? false;
  set secretUnlocked(bool v) => _prefs.setBool('secret', v);

  /// Версия оформления: при большом обновлении дизайна один раз включаем новый стиль.
  int get design => _prefs.getInt('design') ?? 0;
  set design(int v) => _prefs.setInt('design', v);

  bool get introSeen => _prefs.getBool('intro') ?? false;
  set introSeen(bool v) => _prefs.setBool('intro', v);

  String? get lastDeviceId => _prefs.getString('lastDevice');
  set lastDeviceId(String? v) {
    if (v == lastDeviceId) return;
    // Позже, а не прямо сейчас — чтобы не мешать перерисовке экрана.
    Future<void>.microtask(() => rev.value++);
    if (v == null) {
      _prefs.remove('lastDevice');
    } else {
      _prefs.setString('lastDevice', v);
    }
  }

  Device? get lastDevice {
    final id = lastDeviceId;
    for (final d in devices) {
      if (d.id == id) return d;
    }
    return devices.isEmpty ? null : devices.first;
  }

  void log(String emoji, String text) {
    final list = [HistoryItem(emoji, text, DateTime.now()), ...history.value];
    history.value = list.length > 40 ? list.sublist(0, 40) : list;
    _prefs.setString('history', jsonEncode(history.value.map((h) => h.toJson()).toList()));
  }

  void clearHistory() {
    history.value = const [];
    _prefs.remove('history');
  }

  bool isFavorite(String id) => favorites.value.contains(id);

  void toggleFavorite(String id) {
    final s = Set<String>.of(favorites.value);
    if (!s.remove(id)) s.add(id);
    favorites.value = s;
    _prefs.setStringList('favorites', s.toList());
  }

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
    try {
      final h = _prefs.getString('history');
      if (h != null) {
        history.value = [for (final e in jsonDecode(h) as List) HistoryItem.fromJson(Map<String, dynamic>.from(e as Map))];
      }
    } catch (_) {}
    favorites.value = (_prefs.getStringList('favorites') ?? const <String>[]).toSet();
  }

  /// Меняется при любом изменении списка устройств — экраны обновляются сами.
  final ValueNotifier<int> rev = ValueNotifier<int>(0);

  Future<void> save() async {
    rev.value++;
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
