// Поиск телевизоров и проекторов в домашней Wi-Fi сети.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../drivers/samsung.dart';
import '../models.dart';

class FoundDevice {
  final String ip;
  final DeviceType type;
  final String name;
  FoundDevice(this.ip, this.type, this.name);
}

bool _isPrivate(String ip) {
  if (ip.startsWith('192.168.') || ip.startsWith('10.')) return true;
  if (ip.startsWith('172.')) {
    final second = int.tryParse(ip.split('.')[1]) ?? 0;
    return second >= 16 && second <= 31;
  }
  return false;
}

/// Адреса телефона в домашней сети, например "192.168.1.".
Future<List<String>> localPrefixes() async {
  final out = <String>{};
  try {
    final ifs = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
    for (final i in ifs) {
      final lname = i.name.toLowerCase();
      // мобильный интернет пропускаем
      if (lname.startsWith('rmnet') || lname.startsWith('pdp_ip') || lname.startsWith('ccmni')) continue;
      for (final a in i.addresses) {
        if (_isPrivate(a.address)) {
          final p = a.address.split('.');
          out.add('${p[0]}.${p[1]}.${p[2]}.');
        }
      }
    }
  } catch (_) {}
  return out.toList();
}

Future<bool> isPortOpen(String ip, int port) async {
  try {
    final s = await Socket.connect(ip, port, timeout: const Duration(milliseconds: 800));
    s.destroy();
    return true;
  } catch (_) {
    return false;
  }
}

/// Проверка одного адреса. cast — есть ли Chromecast (можно показывать картинки).
Future<(FoundDevice?, bool)> probe(String ip) async {
  final ports = [6466, 8002, 8001, 3001, 3000, 3629, 7142, 4352, 8009];
  final open = await Future.wait(ports.map((p) => isPortOpen(ip, p)));
  final last = ip.split('.').last;
  final cast = open[8];
  if (open[0]) return (FoundDevice(ip, DeviceType.androidTv, 'Android TV / Xiaomi (.$last)'), cast);
  if (open[1] || open[2]) {
    final n = await samsungName(ip);
    return (FoundDevice(ip, DeviceType.samsung, n ?? 'Samsung TV (.$last)'), cast);
  }
  if (open[3] || open[4]) return (FoundDevice(ip, DeviceType.lg, 'LG TV (.$last)'), cast);
  if (open[5]) return (FoundDevice(ip, DeviceType.epson, 'Проектор Epson (.$last)'), cast);
  if (open[6]) return (FoundDevice(ip, DeviceType.nec, 'Проектор NEC (.$last)'), cast);
  if (open[7]) return (FoundDevice(ip, DeviceType.projector, 'Проектор (.$last)'), cast);
  return (null, cast);
}

/// Проверяет все адреса сети. onProgress — от 0 до 1.
Future<List<FoundDevice>> scanNetwork({
  required void Function(double progress) onProgress,
  required void Function(FoundDevice d) onFound,
  void Function(String ip)? onCast,
}) async {
  final prefixes = await localPrefixes();
  if (prefixes.isEmpty) {
    throw Exception('Телефон не подключён к Wi-Fi.');
  }
  final ips = <String>[
    for (final p in prefixes)
      for (var i = 1; i < 255; i++) '$p$i',
  ];
  final found = <FoundDevice>[];
  var done = 0;
  var index = 0;
  const workers = 48;

  Future<void> worker() async {
    while (index < ips.length) {
      final ip = ips[index];
      index++;
      final r = await probe(ip);
      final d = r.$1;
      if (d != null) {
        found.add(d);
        onFound(d);
      }
      if (r.$2 && onCast != null) onCast(ip);
      done++;
      onProgress(done / ips.length);
    }
  }

  await Future.wait(List.generate(workers, (_) => worker()));
  return found;
}

/// Общий поиск: один на всё приложение, результаты запоминаются.
class NetScan {
  NetScan._();
  static final NetScan instance = NetScan._();

  final ValueNotifier<List<FoundDevice>> found = ValueNotifier<List<FoundDevice>>(const []);
  final ValueNotifier<Set<String>> castIps = ValueNotifier<Set<String>>(const {});
  final ValueNotifier<double?> progress = ValueNotifier<double?>(null);
  final ValueNotifier<String?> error = ValueNotifier<String?>(null);
  DateTime? _last;
  Future<void>? _running;

  bool get scanning => _running != null;

  /// Ищет, если давно не искали (или force).
  Future<void> scan({bool force = false}) {
    final r = _running;
    if (r != null) return r;
    final last = _last;
    if (!force && last != null && DateTime.now().difference(last).inSeconds < 90) {
      return Future<void>.value();
    }
    final f = _scan();
    _running = f;
    return f;
  }

  Future<void> _scan() async {
    progress.value = 0;
    error.value = null;
    final list = <FoundDevice>[];
    final casts = <String>{};
    try {
      await scanNetwork(
        onProgress: (p) => progress.value = p,
        onFound: (d) {
          list.add(d);
          found.value = List<FoundDevice>.of(list);
        },
        onCast: (ip) {
          casts.add(ip);
          castIps.value = Set<String>.of(casts);
        },
      );
      found.value = List<FoundDevice>.of(list);
      castIps.value = Set<String>.of(casts);
      _last = DateTime.now();
    } catch (e) {
      error.value = e.toString().replaceFirst('Exception: ', '');
    }
    progress.value = null;
    _running = null;
  }
}
