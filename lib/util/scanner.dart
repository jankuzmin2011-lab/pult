// Поиск телевизоров и проекторов в домашней Wi-Fi сети.
import 'dart:async';
import 'dart:io';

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

Future<FoundDevice?> probe(String ip) async {
  final ports = [6466, 8002, 8001, 3001, 3000, 3629, 7142, 4352];
  final open = await Future.wait(ports.map((p) => isPortOpen(ip, p)));
  final last = ip.split('.').last;
  if (open[0]) return FoundDevice(ip, DeviceType.androidTv, 'Android TV / Xiaomi (.$last)');
  if (open[1] || open[2]) {
    final n = await samsungName(ip);
    return FoundDevice(ip, DeviceType.samsung, n ?? 'Samsung TV (.$last)');
  }
  if (open[3] || open[4]) return FoundDevice(ip, DeviceType.lg, 'LG TV (.$last)');
  if (open[5]) return FoundDevice(ip, DeviceType.epson, 'Проектор Epson (.$last)');
  if (open[6]) return FoundDevice(ip, DeviceType.nec, 'Проектор NEC (.$last)');
  if (open[7]) return FoundDevice(ip, DeviceType.projector, 'Проектор (.$last)');
  return null;
}

/// Проверяет все адреса сети. onProgress — от 0 до 1.
Future<List<FoundDevice>> scanNetwork({
  required void Function(double progress) onProgress,
  required void Function(FoundDevice d) onFound,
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
  const workers = 40;

  Future<void> worker() async {
    while (index < ips.length) {
      final ip = ips[index];
      index++;
      final d = await probe(ip);
      if (d != null) {
        found.add(d);
        onFound(d);
      }
      done++;
      onProgress(done / ips.length);
    }
  }

  await Future.wait(List.generate(workers, (_) => worker()));
  return found;
}
