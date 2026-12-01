// DLNA: показывает картинку на телевизорах Samsung, LG, Sony, Philips и др.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

class DlnaRenderer {
  final String name;
  final String ip;
  final Uri controlUrl;
  DlnaRenderer(this.name, this.ip, this.controlUrl);
}

String? _tag(String xml, String tag) {
  final m = RegExp('<(?:[a-zA-Z0-9]+:)?$tag[^>]*>([\\s\\S]*?)</(?:[a-zA-Z0-9]+:)?$tag>').firstMatch(xml);
  return m?.group(1)?.trim();
}

String _escape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

Future<String> _get(Uri url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  try {
    final req = await client.getUrl(url);
    final res = await req.close().timeout(const Duration(seconds: 4));
    return await res.transform(utf8.decoder).join();
  } finally {
    client.close(force: true);
  }
}

Future<DlnaRenderer?> _describe(String location) async {
  try {
    final url = Uri.parse(location);
    final xml = await _get(url);
    final name = _tag(xml, 'friendlyName') ?? url.host;
    final base = _tag(xml, 'URLBase');
    final baseUri = (base != null && base.isNotEmpty) ? Uri.parse(base) : url;
    final services = RegExp(r'<(?:[a-zA-Z0-9]+:)?service>([\s\S]*?)</(?:[a-zA-Z0-9]+:)?service>').allMatches(xml);
    for (final s in services) {
      final body = s.group(1) ?? '';
      final type = _tag(body, 'serviceType') ?? '';
      if (!type.contains('AVTransport')) continue;
      final control = _tag(body, 'controlURL');
      if (control == null) continue;
      return DlnaRenderer(name, url.host, baseUri.resolve(control));
    }
  } catch (_) {}
  return null;
}

/// Ищет телевизоры, которые умеют принимать картинки по DLNA.
Future<List<DlnaRenderer>> discoverDlna() async {
  final locations = <String>{};
  RawDatagramSocket? sock;
  try {
    sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    final s = sock;
    s.listen((ev) {
      if (ev != RawSocketEvent.read) return;
      final d = s.receive();
      if (d == null) return;
      final text = utf8.decode(d.data, allowMalformed: true);
      final m = RegExp(r'^location:\s*(\S+)', caseSensitive: false, multiLine: true).firstMatch(text);
      final loc = m?.group(1);
      if (loc != null) locations.add(loc.trim());
    });
    const msg = 'M-SEARCH * HTTP/1.1\r\n'
        'HOST: 239.255.255.250:1900\r\n'
        'MAN: "ssdp:discover"\r\n'
        'MX: 2\r\n'
        'ST: urn:schemas-upnp-org:service:AVTransport:1\r\n\r\n';
    final group = InternetAddress('239.255.255.250');
    for (var i = 0; i < 3; i++) {
      try {
        s.send(utf8.encode(msg), group, 1900);
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    await Future<void>.delayed(const Duration(milliseconds: 2500));
  } catch (_) {
  } finally {
    sock?.close();
  }
  final found = await Future.wait(locations.map(_describe));
  final out = <DlnaRenderer>[];
  for (final r in found) {
    if (r != null && !out.any((x) => x.ip == r.ip)) out.add(r);
  }
  return out;
}

Future<void> _soap(DlnaRenderer r, String action, String args) async {
  final body = '<?xml version="1.0" encoding="utf-8"?>'
      '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" '
      's:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/"><s:Body>'
      '<u:$action xmlns:u="urn:schemas-upnp-org:service:AVTransport:1">$args</u:$action>'
      '</s:Body></s:Envelope>';
  final bytes = utf8.encode(body);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
  try {
    final req = await client.postUrl(r.controlUrl);
    req.headers.set(HttpHeaders.contentTypeHeader, 'text/xml; charset="utf-8"');
    req.headers.set('SOAPAction', '"urn:schemas-upnp-org:service:AVTransport:1#$action"');
    req.contentLength = bytes.length;
    req.add(bytes);
    final res = await req.close().timeout(const Duration(seconds: 8));
    await res.drain<void>();
    if (res.statusCode >= 400) {
      throw Exception('DLNA $action: ${res.statusCode}');
    }
  } finally {
    client.close(force: true);
  }
}

/// Показать картинку по ссылке на DLNA-телевизоре.
Future<void> dlnaShow(DlnaRenderer r, String url, String mime) async {
  final upnpClass = mime.startsWith('audio')
      ? 'object.item.audioItem.musicTrack'
      : mime.startsWith('video')
          ? 'object.item.videoItem'
          : 'object.item.imageItem.photo';
  final meta = '<DIDL-Lite xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/" '
      'xmlns:dc="http://purl.org/dc/elements/1.1/" '
      'xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/">'
      '<item id="0" parentID="-1" restricted="1"><dc:title>Pult</dc:title>'
      '<upnp:class>$upnpClass</upnp:class>'
      '<res protocolInfo="http-get:*:$mime:*">${_escape(url)}</res></item></DIDL-Lite>';
  try {
    await _soap(r, 'Stop', '<InstanceID>0</InstanceID>');
  } catch (_) {}
  await _soap(
    r,
    'SetAVTransportURI',
    '<InstanceID>0</InstanceID><CurrentURI>${_escape(url)}</CurrentURI>'
        '<CurrentURIMetaData>${_escape(meta)}</CurrentURIMetaData>',
  );
  try {
    await _soap(r, 'Play', '<InstanceID>0</InstanceID><Speed>1</Speed>');
  } catch (_) {
    // Для картинок некоторые телевизоры не требуют Play.
  }
}

Future<void> dlnaStop(DlnaRenderer r) async {
  try {
    await _soap(r, 'Stop', '<InstanceID>0</InstanceID>');
  } catch (_) {}
}
