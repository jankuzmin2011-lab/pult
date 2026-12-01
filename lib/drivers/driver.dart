import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models.dart';

/// Все кнопки пульта.
enum RKey {
  power,
  up,
  down,
  left,
  right,
  ok,
  back,
  home,
  menu,
  settings,
  input,
  volUp,
  volDown,
  mute,
  chUp,
  chDown,
  play,
  pause,
  stop,
  rewind,
  forward,
  prev,
  next,
  youtube,
  netflix,
  // проектор
  powerOn,
  powerOff,
  picMuteOn,
  picMuteOff,
  hdmi1,
  hdmi2,
  pc,
}

enum ConnState { idle, connecting, waitingApproval, needCode, connected, error }

class ConnStatus {
  final ConnState state;
  final String message;
  const ConnStatus(this.state, [this.message = '']);
}

class RemoteError implements Exception {
  final String message;
  RemoteError(this.message);
  @override
  String toString() => message;
}

String netError(Object e) {
  if (e is RemoteError) return e.message;
  if (e is TimeoutException) {
    return 'Устройство не отвечает. Проверь, что оно включено и подключено к той же Wi-Fi сети, что и телефон.';
  }
  if (e is SocketException || e is WebSocketException) {
    return 'Не получается подключиться. Проверь, что устройство включено и телефон в той же Wi-Fi сети.';
  }
  return 'Ошибка: $e';
}

abstract class RemoteDriver {
  RemoteDriver(this.device);

  final Device device;
  final ValueNotifier<ConnStatus> status = ValueNotifier(const ConnStatus(ConnState.idle));
  bool disposed = false;

  ConnState get st => status.value.state;

  /// Какие кнопки умеет это устройство.
  Set<RKey> get supported;

  Future<void> connect();

  Future<void> send(RKey key);

  /// Ввод кода с экрана телевизора (нужно только для Android TV).
  Future<void> submitCode(String code) async {}

  void setState(ConnState s, [String message = '']) {
    if (disposed) return;
    status.value = ConnStatus(s, message);
  }

  void fail(String message) => setState(ConnState.error, message);

  /// true — если можно отправлять команды прямо сейчас.
  Future<bool> ensureConnected() async {
    if (st == ConnState.connected) return true;
    if (st == ConnState.connecting || st == ConnState.waitingApproval || st == ConnState.needCode) {
      return false;
    }
    await connect();
    return st == ConnState.connected;
  }

  @mustCallSuper
  void dispose() {
    disposed = true;
  }
}
