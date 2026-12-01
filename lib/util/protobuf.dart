// Минимальная реализация protobuf: этого хватает для протокола Android TV Remote v2.
import 'dart:convert';
import 'dart:typed_data';

class ProtoWriter {
  final BytesBuilder _b = BytesBuilder();

  static Uint8List varintBytes(int value) {
    final out = BytesBuilder();
    var v = value;
    while (v >= 0x80) {
      out.addByte((v & 0x7F) | 0x80);
      v = v >> 7;
    }
    out.addByte(v);
    return out.toBytes();
  }

  void _tag(int field, int wireType) => _b.add(varintBytes((field << 3) | wireType));

  void int32(int field, int value) {
    _tag(field, 0);
    _b.add(varintBytes(value));
  }

  void bytes(int field, List<int> value) {
    _tag(field, 2);
    _b.add(varintBytes(value.length));
    _b.add(value);
  }

  void string(int field, String value) => bytes(field, utf8.encode(value));

  void message(int field, ProtoWriter inner) => bytes(field, inner.toBytes());

  Uint8List toBytes() => _b.toBytes();

  /// Сообщение с префиксом длины (так их передаёт телевизор).
  Uint8List delimited() {
    final body = toBytes();
    return Uint8List.fromList([...varintBytes(body.length), ...body]);
  }
}

class ProtoMsg {
  final Map<int, List<Object>> fields = {};

  ProtoMsg(Uint8List data) {
    var i = 0;
    int readVarint() {
      var result = 0;
      var shift = 0;
      while (true) {
        final b = data[i];
        i++;
        result = result | ((b & 0x7F) << shift);
        if ((b & 0x80) == 0) break;
        shift += 7;
      }
      return result;
    }

    while (i < data.length) {
      final key = readVarint();
      final field = key >> 3;
      final wire = key & 7;
      Object value;
      if (wire == 0) {
        value = readVarint();
      } else if (wire == 1) {
        value = Uint8List.sublistView(data, i, i + 8);
        i += 8;
      } else if (wire == 2) {
        final len = readVarint();
        value = Uint8List.sublistView(data, i, i + len);
        i += len;
      } else if (wire == 5) {
        value = Uint8List.sublistView(data, i, i + 4);
        i += 4;
      } else {
        throw FormatException('protobuf: wire type $wire');
      }
      fields.putIfAbsent(field, () => <Object>[]).add(value);
    }
  }

  bool has(int field) => fields.containsKey(field);

  int intOf(int field, [int fallback = 0]) {
    final v = fields[field]?.first;
    return v is int ? v : fallback;
  }

  String str(int field) {
    final v = fields[field]?.first;
    return v is Uint8List ? utf8.decode(v, allowMalformed: true) : '';
  }

  ProtoMsg? msg(int field) {
    final v = fields[field]?.first;
    return v is Uint8List ? ProtoMsg(v) : null;
  }
}

/// Собирает сообщения "длина + данные" из потока байтов.
class DelimitedReader {
  final List<int> _buf = <int>[];

  List<Uint8List> add(List<int> data) {
    _buf.addAll(data);
    final out = <Uint8List>[];
    while (true) {
      var len = 0;
      var shift = 0;
      var i = 0;
      var complete = false;
      while (i < _buf.length) {
        final b = _buf[i];
        i++;
        len = len | ((b & 0x7F) << shift);
        if ((b & 0x80) == 0) {
          complete = true;
          break;
        }
        shift += 7;
      }
      if (!complete || _buf.length < i + len) break;
      out.add(Uint8List.fromList(_buf.sublist(i, i + len)));
      _buf.removeRange(0, i + len);
    }
    return out;
  }
}
