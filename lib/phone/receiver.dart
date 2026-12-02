// «Принимать приколы»: телефон друга ждёт команды по Wi-Fi (порт 47800).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

class PrankCommand {
  final String type; // sound, pic, anim, text, vibrate, torch, flash, volume, stop
  final String id;
  final int n;
  PrankCommand(this.type, this.id, this.n);
}

class Receiver {
  Receiver._();
  static final Receiver instance = Receiver._();

  static const int port = 47800;
  HttpServer? _server;
  final ValueNotifier<PrankCommand?> last = ValueNotifier<PrankCommand?>(null);
  String name = 'Телефон ${100 + Random().nextInt(900)}';
  int _n = 0;

  bool get running => _server != null;

  Future<void> start() async {
    if (_server != null) return;
    final s = await HttpServer.bind(InternetAddress.anyIPv4, port, shared: true);
    _server = s;
    s.listen((req) {
      _handle(req);
    });
  }

  Future<void> stop() async {
    final s = _server;
    _server = null;
    await s?.close(force: true);
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    try {
      res.headers.contentType = ContentType.json;
      final path = req.uri.path;
      if (path == '/hello') {
        res.write(jsonEncode({'app': 'pult', 'name': name}));
      } else if (path == '/cmd' && req.method == 'POST') {
        final body = await utf8.decoder.bind(req).join();
        final j = jsonDecode(body);
        if (j is Map) {
          last.value = PrankCommand('${j['type']}', '${j['id'] ?? ''}', ++_n);
          res.write(jsonEncode({'ok': true}));
        } else {
          res.statusCode = HttpStatus.badRequest;
        }
      } else {
        res.statusCode = HttpStatus.notFound;
      }
    } catch (_) {
      res.statusCode = HttpStatus.internalServerError;
    }
    try {
      await res.close();
    } catch (_) {}
  }
}
