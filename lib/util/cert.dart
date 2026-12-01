// Создание собственного сертификата телефона (нужен для Android TV / Xiaomi)
// и чтение RSA-ключа из сертификата телевизора.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

class ClientCert {
  final String certPem;
  final String keyPem;
  const ClientCert(this.certPem, this.keyPem);
}

class RsaPub {
  final List<int> modulus;
  final List<int> exponent;
  const RsaPub(this.modulus, this.exponent);
}

// ---------- DER: запись ----------

const List<int> _oidRsa = [0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, 0x01];
const List<int> _oidSha256Rsa = [0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, 0x0B];
const List<int> _oidCommonName = [0x06, 0x03, 0x55, 0x04, 0x03];
const List<int> _derNull = [0x05, 0x00];

List<int> _tlv(int tag, List<int> content) {
  final out = <int>[tag];
  final len = content.length;
  if (len < 128) {
    out.add(len);
  } else {
    final lenBytes = <int>[];
    var l = len;
    while (l > 0) {
      lenBytes.insert(0, l & 0xFF);
      l = l >> 8;
    }
    out.add(0x80 | lenBytes.length);
    out.addAll(lenBytes);
  }
  out.addAll(content);
  return out;
}

List<int> _seq(List<List<int>> items) => _tlv(0x30, [for (final i in items) ...i]);

List<int> _unsignedBytes(BigInt v) {
  var hex = v.toRadixString(16);
  if (hex.length.isOdd) hex = '0$hex';
  final out = <int>[];
  for (var i = 0; i < hex.length; i += 2) {
    out.add(int.parse(hex.substring(i, i + 2), radix: 16));
  }
  return out;
}

List<int> _int(BigInt v) {
  var b = _unsignedBytes(v);
  if ((b[0] & 0x80) != 0) b = [0, ...b];
  return _tlv(0x02, b);
}

List<int> _name(String cn) => _seq([
      _tlv(0x31, _seq([_oidCommonName, _tlv(0x0C, utf8.encode(cn))]))
    ]);

String _two(int n) => n.toString().padLeft(2, '0');

List<int> _utcTime(DateTime t) {
  final u = t.toUtc();
  final s = '${_two(u.year % 100)}${_two(u.month)}${_two(u.day)}'
      '${_two(u.hour)}${_two(u.minute)}${_two(u.second)}Z';
  return _tlv(0x17, ascii.encode(s));
}

String _pem(String label, List<int> der) {
  final b64 = base64.encode(der);
  final lines = <String>[];
  for (var i = 0; i < b64.length; i += 64) {
    lines.add(b64.substring(i, min(i + 64, b64.length)));
  }
  return '-----BEGIN $label-----\n${lines.join('\n')}\n-----END $label-----\n';
}

/// Долгая операция (несколько секунд) — запускать в отдельном потоке (Isolate.run).
ClientCert generateClientCert() {
  final rnd = Random.secure();
  final seed = Uint8List.fromList(List<int>.generate(32, (_) => rnd.nextInt(256)));
  final secureRandom = FortunaRandom()..seed(KeyParameter(seed));

  final gen = RSAKeyGenerator()
    ..init(ParametersWithRandom(
        RSAKeyGeneratorParameters(BigInt.from(65537), 2048, 64), secureRandom));
  final pair = gen.generateKeyPair();
  final pub = pair.publicKey as RSAPublicKey;
  final priv = pair.privateKey as RSAPrivateKey;

  final n = pub.modulus!;
  final e = BigInt.from(65537);
  final d = priv.privateExponent!;
  final p = priv.p!;
  final q = priv.q!;

  final algId = _seq([_oidSha256Rsa, _derNull]);
  final name = _name('atvremote');
  final now = DateTime.now().toUtc();
  final spki = _seq([
    _seq([_oidRsa, _derNull]),
    _tlv(0x03, [0, ..._seq([_int(n), _int(e)])]),
  ]);
  final tbs = _seq([
    _tlv(0xA0, _int(BigInt.from(2))), // версия v3
    _int(BigInt.from(rnd.nextInt(0x7FFFFFFF) + 1)),
    algId,
    name,
    _seq([_utcTime(now.subtract(const Duration(days: 1))), _utcTime(now.add(const Duration(days: 3650)))]),
    name,
    spki,
  ]);

  final signer = RSASigner(SHA256Digest(), '0609608648016503040201');
  signer.init(true, PrivateKeyParameter<RSAPrivateKey>(priv));
  final sig = signer.generateSignature(Uint8List.fromList(tbs));
  final certDer = _seq([tbs, algId, _tlv(0x03, [0, ...sig.bytes])]);

  final pkcs1 = _seq([
    _int(BigInt.zero),
    _int(n),
    _int(e),
    _int(d),
    _int(p),
    _int(q),
    _int(d % (p - BigInt.one)),
    _int(d % (q - BigInt.one)),
    _int(q.modInverse(p)),
  ]);
  final pkcs8 = _seq([
    _int(BigInt.zero),
    _seq([_oidRsa, _derNull]),
    _tlv(0x04, pkcs1),
  ]);

  return ClientCert(_pem('CERTIFICATE', certDer), _pem('PRIVATE KEY', pkcs8));
}

// ---------- DER: чтение ----------

class _Der {
  final int tag;
  final Uint8List content;
  final int end;
  _Der(this.tag, this.content, this.end);
}

_Der _read(Uint8List d, int pos) {
  final tag = d[pos];
  var i = pos + 1;
  var len = d[i];
  i++;
  if ((len & 0x80) != 0) {
    final count = len & 0x7F;
    len = 0;
    for (var k = 0; k < count; k++) {
      len = (len << 8) | d[i];
      i++;
    }
  }
  return _Der(tag, Uint8List.sublistView(d, i, i + len), i + len);
}

List<_Der> _children(Uint8List content) {
  final out = <_Der>[];
  var pos = 0;
  while (pos < content.length) {
    final el = _read(content, pos);
    out.add(el);
    pos = el.end;
  }
  return out;
}

List<int> _stripZeros(Uint8List b) {
  var start = 0;
  while (start < b.length - 1 && b[start] == 0) {
    start++;
  }
  return b.sublist(start);
}

Uint8List pemToDer(String pem) {
  final body = pem
      .split('\n')
      .where((l) => !l.startsWith('-----') && l.trim().isNotEmpty)
      .map((l) => l.trim())
      .join();
  return base64.decode(body);
}

RsaPub rsaFromCertDer(Uint8List der) {
  final cert = _read(der, 0);
  final tbs = _children(cert.content)[0];
  final parts = _children(tbs.content);
  final spkiIndex = parts[0].tag == 0xA0 ? 6 : 5;
  final spki = _children(parts[spkiIndex].content);
  final bitString = spki[1].content;
  final rsa = _read(Uint8List.sublistView(bitString, 1), 0);
  final ints = _children(rsa.content);
  return RsaPub(_stripZeros(ints[0].content), _stripZeros(ints[1].content));
}

List<int> hexToBytes(String hex) {
  final out = <int>[];
  for (var i = 0; i + 1 < hex.length; i += 2) {
    out.add(int.parse(hex.substring(i, i + 2), radix: 16));
  }
  return out;
}
