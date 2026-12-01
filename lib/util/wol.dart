import 'dart:io';

/// Wake-on-LAN: "будит" выключенный телевизор по его MAC-адресу.
Future<bool> wakeOnLan(String mac, String ip) async {
  final parts = mac.split(RegExp('[:-]'));
  if (parts.length != 6) return false;
  final macBytes = parts.map((h) => int.parse(h, radix: 16)).toList();
  final packet = <int>[
    for (var i = 0; i < 6; i++) 0xFF,
    for (var i = 0; i < 16; i++) ...macBytes,
  ];
  try {
    final sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    sock.broadcastEnabled = true;
    final targets = <InternetAddress>[InternetAddress('255.255.255.255')];
    final ipParts = ip.split('.');
    if (ipParts.length == 4) {
      targets.add(InternetAddress('${ipParts[0]}.${ipParts[1]}.${ipParts[2]}.255'));
      targets.add(InternetAddress(ip));
    }
    for (var round = 0; round < 3; round++) {
      for (final t in targets) {
        for (final port in [9, 7]) {
          try {
            sock.send(packet, t, port);
          } catch (_) {}
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    sock.close();
    return true;
  } catch (_) {
    return false;
  }
}
