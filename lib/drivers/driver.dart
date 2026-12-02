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
  info,
  guide,
  volUp,
  volDown,
  mute,
  chUp,
  chDown,
  play,
  pause,
  playPause,
  stop,
  rewind,
  forward,
  prev,
  next,
  youtube,
  netflix,
  red,
  green,
  yellow,
  blue,
  num0,
  num1,
  num2,
  num3,
  num4,
  num5,
  num6,
  num7,
  num8,
  num9,
  sleep,
  // проектор
  powerOn,
  powerOff,
  freeze,
  blank,
  picMuteOn,
  picMuteOff,
  soundMuteOn,
  soundMuteOff,
  allMuteOn,
  allMuteOff,
  freezeOn,
  freezeOff,
  zoomIn,
  zoomOut,
  focusIn,
  focusOut,
  keystoneUp,
  keystoneDown,
  aspect,
  autoAdjust,
  colorMode,
  flipOn,
  flipOff,
  blueScreen,
  blackScreen,
  logoScreen,
  mirror,
  ceiling,
  ecoToggle,
  nextSource,
  sourceRestore,
  hdmi1,
  hdmi2,
  pc,
  video,
  usb,
  lan,
}

/// Числа 0–9 для цифровых кнопок.
const List<RKey> numberKeys = [
  RKey.num0,
  RKey.num1,
  RKey.num2,
  RKey.num3,
  RKey.num4,
  RKey.num5,
  RKey.num6,
  RKey.num7,
  RKey.num8,
  RKey.num9,
];

enum ConnState { idle, connecting, waitingApproval, needCode, connected, error }

class ConnStatus {
  final ConnState state;
  final String message;
  const ConnStatus(this.state, [this.message = '']);
}

/// Особая функция устройства (сообщение на экран, открыть видео и т.п.).
class ExtraAction {
  final String emoji;
  final String title;

  /// Если не null — сначала спросить текст у пользователя (это подсказка).
  final String? askText;
  final Future<void> Function(String text) run;
  const ExtraAction(this.emoji, this.title, this.run, {this.askText});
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

  /// Особые функции (для вкладки «Приколы» и «Ещё»).
  List<ExtraAction> get extras => const [];

  /// Все кнопки оригинального пульта (для ИК).
  List<String> get namedButtons => const [];

  Future<void> pressNamed(String name) async {}

  /// Как подключено: Wi-Fi, ИК или Bluetooth.
  String get via => 'Wi-Fi';

  /// Ввод кода с экрана телевизора (нужно только для Android TV).
  Future<void> submitCode(String code) async {}

  void setState(ConnState s, [String message = '']) {
    if (disposed) return;
    status.value = ConnStatus(s, message);
  }

  /// true — устройство просит пароль (показываем кнопку «Ввести пароль»).
  bool needsPassword = false;

  void fail(String message) {
    needsPassword = message.toLowerCase().contains('пароль');
    setState(ConnState.error, message);
  }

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
