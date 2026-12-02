// Поиск телевизоров, проекторов и телефонов в Wi-Fi.
// Ищем сразу несколькими способами:
//  1) проверяем «двери» (порты) на всех адресах сети;
//  2) спрашиваем всех по UPnP/SSDP (телевизоры, проекторы и приставки сами называют марку);
//  3) отдельный поиск проекторов Epson (ESC/VP.net HELLO) и PJLink (SRCH).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../drivers/samsung.dart';
import '../models.dart';

class FoundDevice {
  final String ip;
  final DeviceType type;
  final String name;
  FoundDevice(this.ip, this.type, this.name);
}

/// Любое устройство, которое ответило (для экрана «Что есть в сети»).
class NetHost {
  final String ip;
  final Set<int> ports = <int>{};
  String? maker;
  String? model;
  String? name;
  NetHost(this.ip);

  String get label {
    final parts = [name, maker, model].whereType<String>().where((s) => s.isNotEmpty).toSet().toList();
    return parts.isEmpty ? 'Устройство .${ip.split('.').last}' : parts.join(' • ');
  }
}

class NetInfo {
  final String ip;
  final int prefix;
  NetInfo(this.ip, this.prefix);
}

const MethodChannel _net = MethodChannel('pult/net');

bool _isPrivate(String ip) {
  if (ip.startsWith('192.168.') || ip.startsWith('10.')) return true;
  if (ip.startsWith('172.')) {
    final second = int.tryParse(ip.split('.')[1]) ?? 0;
    return second >= 16 && second <= 31;
  }
  return false;
}

bool _isMobileIface(String name) {
  final n = name.toLowerCase();
  return n.startsWith('rmnet') || n.startsWith('pdp_ip') || n.startsWith('ccmni') || n.startsWith('v4-rmnet');
}

/// Адрес телефона в Wi-Fi и размер сети.
Future<List<NetInfo>> netInfo() async {
  final out = <NetInfo>[];
  try {
    final list = await _net.invokeMethod<List<dynamic>>('info');
    for (final e in list ?? const []) {
      if (e is! Map) continue;
      final ip = '${e['ip']}';
      final prefix = (e['prefix'] as num?)?.toInt() ?? 24;
      final name = '${e['name']}';
      if (_isPrivate(ip) && !_isMobileIface(name) && !out.any((x) => x.ip == ip)) out.add(NetInfo(ip, prefix));
    }
  } catch (_) {}
  if (out.isEmpty) {
    try {
      final ifs = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
      for (final i in ifs) {
        if (_isMobileIface(i.name)) continue;
        for (final a in i.addresses) {
          if (_isPrivate(a.address)) out.add(NetInfo(a.address, 24));
        }
      }
    } catch (_) {}
  }
  return out;
}

/// Для совместимости: «192.168.1.» и т.п.
Future<List<String>> localPrefixes() async {
  final info = await netInfo();
  return [
    for (final n in info) n.ip.substring(0, n.ip.lastIndexOf('.') + 1),
  ];
}

int _ipToInt(String ip) {
  final p = ip.split('.').map(int.parse).toList();
  return (p[0] << 24) | (p[1] << 16) | (p[2] << 8) | p[3];
}

String _intToIp(int v) => '${(v >> 24) & 255}.${(v >> 16) & 255}.${(v >> 8) & 255}.${v & 255}';

/// Все адреса сети (не больше 1024: если сеть огромная — ближайшие /22).
List<String> _hosts(NetInfo n) {
  var prefix = n.prefix;
  if (prefix < 22) prefix = 22;
  if (prefix > 30) prefix = 24;
  final mask = (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF;
  final ip = _ipToInt(n.ip);
  final network = ip & mask;
  final broadcast = network | (~mask & 0xFFFFFFFF);
  return [
    for (var a = network + 1; a < broadcast; a++)
      if (a != ip) _intToIp(a),
  ];
}

String _broadcastOf(NetInfo n) {
  final prefix = n.prefix.clamp(8, 30).toInt();
  final mask = (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF;
  return _intToIp((_ipToInt(n.ip) & mask) | (~mask & 0xFFFFFFFF));
}

Future<bool> isPortOpen(String ip, int port, {int ms = 700}) async {
  try {
    final s = await Socket.connect(ip, port, timeout: Duration(milliseconds: ms));
    s.destroy();
    return true;
  } catch (_) {
    return false;
  }
}

Future<String?> _httpGet(String url, {int ms = 2500}) async {
  final client = HttpClient()..connectionTimeout = Duration(milliseconds: ms);
  try {
    final req = await client.getUrl(Uri.parse(url));
    final res = await req.close().timeout(Duration(milliseconds: ms + 1000));
    if (res.statusCode >= 400) {
      await res.drain<void>();
      return null;
    }
    return await res.transform(const Utf8Decoder(allowMalformed: true)).join().timeout(Duration(milliseconds: ms + 1000));
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

/// Имя телефона, на котором открыт «Принимать приколы».
Future<String?> pultPhoneName(String ip) async {
  final body = await _httpGet('http://$ip:47800/hello');
  if (body == null) return null;
  try {
    final j = jsonDecode(body);
    if (j is Map && j['app'] == 'pult') return '${j['name']}';
  } catch (_) {}
  return null;
}

const List<int> _ports = [47800, 6466, 6095, 8002, 8001, 3001, 3000, 3629, 7142, 4352, 8009, 80, 5555, 8008, 9080, 7000];

// ---------- SSDP / UPnP ----------

class _Ssdp {
  String? name;
  String? maker;
  String? model;
  bool renderer = false;
}

String? _tag(String xml, String tag) {
  final m = RegExp('<(?:[a-zA-Z0-9]+:)?$tag>([\\s\\S]*?)</(?:[a-zA-Z0-9]+:)?$tag>').firstMatch(xml);
  final v = m?.group(1)?.trim();
  return (v == null || v.isEmpty) ? null : v;
}

Future<Map<String, _Ssdp>> _ssdpAll(List<NetInfo> nets) async {
  final locations = <String, String>{}; // location → ip
  final renderers = <String>{};
  RawDatagramSocket? sock;
  try {
    sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    final s = sock;
    s.broadcastEnabled = true;
    s.listen((ev) {
      if (ev != RawSocketEvent.read) return;
      final d = s.receive();
      if (d == null) return;
      final text = utf8.decode(d.data, allowMalformed: true);
      final m = RegExp(r'^location:\s*(\S+)', caseSensitive: false, multiLine: true).firstMatch(text);
      final loc = m?.group(1);
      if (loc != null) locations[loc.trim()] = d.address.address;
      if (text.contains('MediaRenderer') || text.contains('AVTransport')) renderers.add(d.address.address);
    });
    for (final st in ['ssdp:all', 'urn:schemas-upnp-org:device:MediaRenderer:1', 'upnp:rootdevice']) {
      final msg = 'M-SEARCH * HTTP/1.1\r\nHOST: 239.255.255.250:1900\r\nMAN: "ssdp:discover"\r\nMX: 2\r\nST: $st\r\n\r\n';
      for (var i = 0; i < 2; i++) {
        try {
          s.send(utf8.encode(msg), InternetAddress('239.255.255.250'), 1900);
        } catch (_) {}
        for (final n in nets) {
          try {
            s.send(utf8.encode(msg), InternetAddress(_broadcastOf(n)), 1900);
          } catch (_) {}
        }
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 2500));
  } catch (_) {
  } finally {
    sock?.close();
  }
  final out = <String, _Ssdp>{};
  final entries = locations.entries.take(40).toList();
  await Future.wait(entries.map((e) async {
    final xml = await _httpGet(e.key, ms: 2000);
    final info = out.putIfAbsent(e.value, () => _Ssdp());
    if (renderers.contains(e.value)) info.renderer = true;
    if (xml == null) return;
    info.name ??= _tag(xml, 'friendlyName');
    info.maker ??= _tag(xml, 'manufacturer');
    info.model ??= _tag(xml, 'modelName');
    if (xml.contains('MediaRenderer')) info.renderer = true;
  }));
  return out;
}

// ---------- Epson HELLO и PJLink SRCH ----------

Future<Set<String>> _udpProbe(List<NetInfo> nets, int port, List<int> payload, bool Function(List<int>) ok) async {
  final found = <String>{};
  RawDatagramSocket? sock;
  try {
    sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    final s = sock;
    s.broadcastEnabled = true;
    s.listen((ev) {
      if (ev != RawSocketEvent.read) return;
      final d = s.receive();
      if (d != null && ok(d.data)) found.add(d.address.address);
    });
    for (var i = 0; i < 3; i++) {
      for (final target in ['255.255.255.255', for (final n in nets) _broadcastOf(n)]) {
        try {
          s.send(payload, InternetAddress(target), port);
        } catch (_) {}
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    await Future<void>.delayed(const Duration(milliseconds: 1500));
  } catch (_) {
  } finally {
    sock?.close();
  }
  return found;
}

Future<Set<String>> _epsonHello(List<NetInfo> nets) => _udpProbe(
      nets,
      3629,
      [...ascii.encode('ESC/VP.net'), 0x10, 0x01, 0x00, 0x00, 0x00, 0x00],
      (d) => d.length >= 10 && ascii.decode(d.sublist(0, 10), allowInvalid: true) == 'ESC/VP.net',
    );

Future<Set<String>> _pjlinkSearch(List<NetInfo> nets) => _udpProbe(
      nets,
      4352,
      ascii.encode('%2SRCH\r'),
      (d) => ascii.decode(d, allowInvalid: true).contains('ACKN'),
    );

DeviceType? _typeByMaker(String? maker, String? model, String? name) {
  final s = '${maker ?? ''} ${model ?? ''} ${name ?? ''}'.toLowerCase();
  if (s.contains('epson')) return DeviceType.epson;
  if (s.contains('nec') || s.contains('sharp nec')) return DeviceType.nec;
  return null;
}

// ---------- Общий поиск ----------

/// Общий поиск: один на всё приложение, результаты запоминаются.
class NetScan {
  NetScan._();
  static final NetScan instance = NetScan._();

  final ValueNotifier<List<FoundDevice>> found = ValueNotifier<List<FoundDevice>>(const []);
  final ValueNotifier<List<NetHost>> hosts = ValueNotifier<List<NetHost>>(const []);
  final ValueNotifier<Set<String>> castIps = ValueNotifier<Set<String>>(const {});
  final ValueNotifier<double?> progress = ValueNotifier<double?>(null);
  final ValueNotifier<String?> error = ValueNotifier<String?>(null);
  final ValueNotifier<String> summary = ValueNotifier<String>('');
  DateTime? _last;
  Future<void>? _running;

  bool get scanning => _running != null;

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
    try {
      await _net.invokeMethod<bool>('multicast', {'on': true});
    } catch (_) {}
    try {
      final nets = await netInfo();
      if (nets.isEmpty) {
        error.value = 'Телефон не подключён к Wi-Fi. Включи Wi-Fi и подключись к той же сети, что и техника.';
        return;
      }
      final ips = <String>[for (final n in nets) ..._hosts(n)];
      summary.value = 'Телефон: ${nets.map((n) => '${n.ip}/${n.prefix}').join(', ')} • проверяю ${ips.length} адресов';

      final hostMap = <String, NetHost>{};
      final devs = <String, FoundDevice>{};
      final casts = <String>{};

      void publish() {
        found.value = devs.values.toList();
        hosts.value = hostMap.values.toList()..sort((a, b) => _ipToInt(a.ip).compareTo(_ipToInt(b.ip)));
        castIps.value = Set<String>.of(casts);
      }

      // UDP-поиски идут параллельно с проверкой портов
      final ssdpF = _ssdpAll(nets);
      final epsonF = _epsonHello(nets);
      final pjF = _pjlinkSearch(nets);

      var done = 0;
      var index = 0;
      Future<void> worker() async {
        while (index < ips.length) {
          final ip = ips[index];
          index++;
          final open = await Future.wait(_ports.map((p) => isPortOpen(ip, p)));
          final ports = <int>{for (var i = 0; i < _ports.length; i++) if (open[i]) _ports[i]};
          if (ports.isNotEmpty) {
            final h = hostMap.putIfAbsent(ip, () => NetHost(ip));
            h.ports.addAll(ports);
            if (ports.contains(8009)) casts.add(ip);
            final d = await _classify(ip, ports);
            if (d != null) devs[ip] = d;
            publish();
          }
          done++;
          progress.value = done / ips.length * 0.95;
        }
      }

      await Future.wait(List.generate(32, (_) => worker()));

      // Добавляем то, что нашлось по UPnP / Epson / PJLink
      final ssdp = await ssdpF;
      final epson = await epsonF;
      final pj = await pjF;
      ssdp.forEach((ip, info) {
        final h = hostMap.putIfAbsent(ip, () => NetHost(ip));
        h.name ??= info.name;
        h.maker ??= info.maker;
        h.model ??= info.model;
        final known = devs[ip];
        if (known != null && info.name != null && known.name.contains('(.')) {
          devs[ip] = FoundDevice(ip, known.type, info.name!);
        }
        final t = _typeByMaker(info.maker, info.model, info.name);
        if (known == null && t != null) {
          devs[ip] = FoundDevice(ip, t, info.name ?? '${info.maker ?? ''} ${info.model ?? ''}'.trim());
        }
      });
      for (final ip in epson) {
        hostMap.putIfAbsent(ip, () => NetHost(ip)).maker ??= 'Epson';
        final known = devs[ip];
        if (known == null || known.type == DeviceType.projector) {
          devs[ip] = FoundDevice(ip, DeviceType.epson, ssdp[ip]?.name ?? 'Проектор Epson (.${ip.split('.').last})');
        }
      }
      for (final ip in pj) {
        hostMap.putIfAbsent(ip, () => NetHost(ip));
        devs.putIfAbsent(ip, () => FoundDevice(ip, DeviceType.projector, ssdp[ip]?.name ?? 'Проектор (.${ip.split('.').last})'));
      }
      publish();
      summary.value = 'Телефон: ${nets.map((n) => '${n.ip}/${n.prefix}').join(', ')} • '
          'проверено ${ips.length} адресов • ответили ${hostMap.length} • узнал ${devs.length}';
      _last = DateTime.now();
    } catch (e) {
      error.value = 'Ошибка поиска: $e';
    } finally {
      progress.value = null;
      _running = null;
      try {
        await _net.invokeMethod<bool>('multicast', {'on': false});
      } catch (_) {}
    }
  }

  Future<FoundDevice?> _classify(String ip, Set<int> p) async {
    final last = ip.split('.').last;
    if (p.contains(47800)) {
      final n = await pultPhoneName(ip);
      if (n != null) return FoundDevice(ip, DeviceType.phone, '📱 $n');
    }
    if (p.contains(6466)) return FoundDevice(ip, DeviceType.androidTv, 'Android TV / Google TV (.$last)');
    if (p.contains(6095)) return FoundDevice(ip, DeviceType.xiaomi, 'Телевизор Xiaomi (.$last)');
    if (p.contains(8002) || p.contains(8001)) {
      final n = await samsungName(ip);
      return FoundDevice(ip, DeviceType.samsung, n ?? 'Samsung TV (.$last)');
    }
    if (p.contains(3001) || p.contains(3000)) return FoundDevice(ip, DeviceType.lg, 'LG TV (.$last)');
    if (p.contains(3629)) return FoundDevice(ip, DeviceType.epson, 'Проектор Epson (.$last)');
    if (p.contains(7142)) return FoundDevice(ip, DeviceType.nec, 'Проектор NEC (.$last)');
    if (p.contains(4352)) return FoundDevice(ip, DeviceType.projector, 'Проектор (.$last)');
    return null;
  }
}

/// Проверка одного адреса (для ручного добавления).
Future<FoundDevice?> probeOne(String ip) async {
  final open = await Future.wait(_ports.map((p) => isPortOpen(ip, p, ms: 1500)));
  final ports = <int>{for (var i = 0; i < _ports.length; i++) if (open[i]) _ports[i]};
  return NetScan.instance._classify(ip, ports);
}
