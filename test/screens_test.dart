// «Фотосессия» экранов: снимки всех основных экранов для проверки вёрстки.
// Запуск: flutter test --update-goldens test/screens_test.dart
// Снимки появляются в test/goldens/, ошибки вёрстки — в test/goldens/report.txt.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home_remote/main.dart';
import 'package:home_remote/models.dart';
import 'package:home_remote/ir/ir.dart';
import 'package:home_remote/ui/kit.dart';
import 'package:home_remote/ui/touchpad.dart';
import 'package:shared_preferences/shared_preferences.dart';

final List<String> _report = <String>[];

Map<String, Object> _dev(String id, String name, String kind, String brand) => {
      'id': id,
      'name': name,
      'ip': '',
      'type': 'ir',
      'extra': {'irRemote': '$kind|$brand|smart', 'irKind': kind, 'brand': brand},
    };

final _epson = _dev('d1', 'Epson', 'projector', 'Epson');
final _nec = _dev('d2', 'NEC', 'projector', 'NEC');
final _samsung = _dev('d3', 'Samsung', 'tv', 'Samsung');
final _xiaomi = _dev('d4', 'Телевизор в зале', 'tv', 'Xiaomi');

Future<void> _loadFonts() async {
  final manifest = json.decode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final f in manifest) {
    final m = f as Map;
    final loader = FontLoader(m['family'] as String);
    for (final font in m['fonts'] as List) {
      loader.addFont(rootBundle.load((font as Map)['asset'] as String));
    }
    await loader.load();
  }
}

void _mockChannels() {
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  Future<Object?> h(MethodCall c) async {
    switch (c.method) {
      case 'hasIr':
        return true;
      case 'info':
        return <Object>[];
      default:
        return null;
    }
  }

  for (final name in ['pult/ir', 'pult/net', 'pult/keys', 'pult/screen', 'pult/bt']) {
    m.setMockMethodCallHandler(MethodChannel(name), h);
  }
  m.setMockMethodCallHandler(SystemChannels.platform, (c) async => null);
}

/// Запуск приложения с нужными настройками.
Future<void> _boot(
  WidgetTester t, {
  List<Map<String, Object>> devices = const [],
  int tab = 0,
  int theme = 2,
  int style = 0,
  int shape = 1,
  int accent = 0,
  Size size = const Size(393, 852),
  double textScale = 1.0,
}) async {
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({
    'devices': jsonEncode(devices),
    'design': 13,
    'style': style,
    'theme': theme,
    'shape': shape,
    'accent': accent,
    'intro': true,
  });
  await t.runAsync(() async {
    await Storage.instance.init();
    await IrDatabase.brands('tv');
  });
  NavState.tab = tab;
  NavState.moreScroll = 0;
  migrateSettings();
  ThemeCtl.apply();
  await t.pumpWidget(const MyApp());
  await _settle(t);
}

/// Даём догрузиться картинкам и доиграть анимациям.
Future<void> _settle(WidgetTester t, [int ms = 900]) async {
  for (var i = 0; i < 3; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await t.pump(Duration(milliseconds: ms ~/ 3));
  }
}

/// Проиграть анимацию по кадрам (а не одним прыжком).
Future<void> _play(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _shot(WidgetTester t, String name) async {
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/$name.png'));
}

/// Снимок с перехватом ошибок вёрстки (вылезание за края и т.п.).
void scene(String name, Future<void> Function(WidgetTester t) body) {
  testWidgets(name, (t) async {
    final old = FlutterError.onError;
    FlutterError.onError = (d) {
      final s = d.exceptionAsString().split('\n').first;
      _report.add('[$name] $s');
    };
    try {
      await body(t);
    } catch (e) {
      _report.add('[$name] EXCEPTION: ${'$e'.split('\n').first}');
    } finally {
      FlutterError.onError = old;
    }
  });
}

Future<void> _scroll(WidgetTester t, double dy) async {
  await t.dragFrom(const Offset(200, 560), Offset(0, -dy));
  await _settle(t, 600);
}

Future<void> _openCard(WidgetTester t, String name) async {
  await t.tap(find.text(name).first);
  await _settle(t, 900);
}

Future<void> _tapText(WidgetTester t, String text) async {
  await t.tap(find.text(text).last);
  await _settle(t, 700);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    _mockChannels();
    await _loadFonts();
  });

  tearDownAll(() {
    final f = File('test/goldens/report.txt');
    f.parent.createSync(recursive: true);
    f.writeAsStringSync(_report.isEmpty ? 'OK: ошибок вёрстки нет\n' : '${_report.join('\n')}\n');
  });

  scene('01_intro', (t) async {
    t.view.physicalSize = const Size(393, 852) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'design': 13, 'style': 0, 'theme': 2});
    await t.runAsync(() async {
      await Storage.instance.init();
      await IrDatabase.brands('tv');
    });
    NavState.tab = 0;
    ThemeCtl.apply();
    await t.pumpWidget(const MyApp());
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump(const Duration(milliseconds: 1150));
    await _shot(t, '01_intro');
    await t.pump(const Duration(seconds: 2));
    await _settle(t);
    await _shot(t, '02_projectors_empty');
  });

  scene('03_projectors', (t) async {
    await _boot(t, devices: [_epson, _nec, _samsung]);
    await _shot(t, '03_projectors');
    await _scroll(t, 520);
    await _shot(t, '04_projectors_scrolled');
    await _scroll(t, 700);
    await _shot(t, '05_projectors_bottom');
  });

  scene('06_projectors_light', (t) async {
    await _boot(t, devices: [_epson, _nec], theme: 1);
    await _shot(t, '06_projectors_light');
  });

  scene('07_tv', (t) async {
    await _boot(t, devices: [_epson, _samsung, _xiaomi], tab: 1);
    await _shot(t, '07_tv');
    await _scroll(t, 560);
    await _shot(t, '08_tv_scrolled');
  });

  scene('09_more', (t) async {
    await _boot(t, devices: [_epson], tab: 2);
    await _shot(t, '09_more');
    await _scroll(t, 600);
    await _shot(t, '10_more_2');
    await _scroll(t, 600);
    await _shot(t, '11_more_3');
  });

  scene('12_remote_tv', (t) async {
    await _boot(t, devices: [_samsung], tab: 1);
    await _openCard(t, 'Samsung');
    await _shot(t, '12_remote_tv');
    await _scroll(t, 500);
    await _shot(t, '13_remote_tv_down');
    await _tapText(t, 'Приколы');
    await _shot(t, '14_remote_tv_fun');
    await _tapText(t, 'Тачпад');
    await _shot(t, '15_remote_tv_touchpad');
    await _tapText(t, 'Звук');
    await _shot(t, '16_remote_tv_knob');
  });

  scene('17_remote_projector', (t) async {
    await _boot(t, devices: [_epson]);
    await _openCard(t, 'Epson');
    await _shot(t, '17_remote_projector');
    await _scroll(t, 500);
    await _shot(t, '18_remote_projector_down');
  });

  scene('19_square_green', (t) async {
    await _boot(t, devices: [_epson, _nec], shape: 2, accent: 2);
    await _shot(t, '19_square_green');
  });

  scene('20_round_light', (t) async {
    await _boot(t, devices: [_samsung], tab: 1, shape: 0, accent: 4, theme: 1);
    await _shot(t, '20_round_light');
  });

  scene('21_small', (t) async {
    await _boot(t, devices: [_epson, _nec], size: const Size(360, 740), textScale: 1.3);
    await _shot(t, '21_small_projectors');
    await _scroll(t, 520);
    await _shot(t, '22_small_projectors_2');
  });

  scene('23_small_more', (t) async {
    await _boot(t, devices: [_epson], tab: 2, size: const Size(360, 740), textScale: 1.3);
    await _scroll(t, 520);
    await _shot(t, '23_small_more');
  });

  scene('24_small_remote', (t) async {
    await _boot(t, devices: [_xiaomi], tab: 1, size: const Size(360, 740), textScale: 1.3);
    await _openCard(t, 'Телевизор в зале');
    await _shot(t, '24_small_remote');
    await _tapText(t, 'Звук');
    await _shot(t, '25_small_knob');
  });

  scene('26_secret', (t) async {
    await _boot(t, devices: [_epson], tab: 3, style: 7);
    await _shot(t, '26_secret');
  });

  scene('28_roulette', (t) async {
    await _boot(t, devices: [_epson]);
    await t.scrollUntilVisible(find.text('Случайный прикол'), 300, scrollable: find.byType(Scrollable).first);
    await _settle(t, 600);
    await _shot(t, '28_roulette_banner');
    await t.tap(find.text('Случайный прикол'));
    await _settle(t, 900);
    await _shot(t, '29_roulette');
    await t.tap(find.text('Крутить'));
    await _play(t, 1500);
    await _shot(t, '30_roulette_spin');
    await _play(t, 3200);
    await _shot(t, '31_roulette_win');
    await t.pump(const Duration(seconds: 3));
  });

  scene('32_quick_power', (t) async {
    await _boot(t, devices: [_epson], tab: 2);
    await _scroll(t, 600);
    await t.tap(find.text('Питание без приложения').hitTestable());
    await _settle(t, 900);
    await _shot(t, '32_quick_power');
  });

  scene('33_secret_reveal', (t) async {
    await _boot(t, devices: [_epson]);
    SecretReveal.show(t.element(find.byType(Scaffold).first));
    await _play(t, 1300);
    await _shot(t, '33_secret_reveal');
    await t.pump(const Duration(seconds: 2));
  });

  scene('34_code_dpad', (t) async {
    await _boot(t, devices: [_samsung], tab: 1);
    await _openCard(t, 'Samsung');
    const seq = [
      Icons.keyboard_arrow_up_rounded,
      Icons.keyboard_arrow_up_rounded,
      Icons.keyboard_arrow_down_rounded,
      Icons.keyboard_arrow_down_rounded,
      Icons.keyboard_arrow_left_rounded,
      Icons.keyboard_arrow_right_rounded,
      Icons.keyboard_arrow_left_rounded,
      Icons.keyboard_arrow_right_rounded,
    ];
    for (final i in seq) {
      await t.tap(find.byIcon(i).first);
      await t.pump(const Duration(milliseconds: 250));
    }
    await _play(t, 500);
    _report.add('[34_code_dpad] секрет открыт: ${Pal.secret}');
    await _shot(t, '34_code_dpad');
  });

  scene('35_code_touchpad', (t) async {
    await _boot(t, devices: [_samsung], tab: 1);
    await _openCard(t, 'Samsung');
    await _tapText(t, 'Тачпад');
    final pad = t.getCenter(find.byType(TouchPad));
    const moves = [
      Offset(0, -140),
      Offset(0, -140),
      Offset(0, 140),
      Offset(0, 140),
      Offset(-140, 0),
      Offset(140, 0),
      Offset(-140, 0),
      Offset(140, 0),
    ];
    for (final m in moves) {
      await t.dragFrom(pad - m / 2, m);
      await t.pump(const Duration(milliseconds: 300));
    }
    await _play(t, 500);
    _report.add('[35_code_touchpad] секрет открыт: ${Pal.secret}');
    await _shot(t, '35_code_touchpad');
  });

  scene('36_code_taps', (t) async {
    await _boot(t, devices: [_epson], tab: 2);
    await _scroll(t, 1600);
    final img = find.text('Пульт 18');
    for (var i = 0; i < 7; i++) {
      await t.tap(img);
      await t.pump(const Duration(milliseconds: 150));
    }
    await _play(t, 500);
    _report.add('[36_code_taps] секрет открыт: ${Pal.secret}');
    await _shot(t, '36_code_taps');
  });

  scene('27_white', (t) async {
    await _boot(t, devices: [_epson, _samsung], style: 13, theme: 1);
    await _shot(t, '27_white');
  });
}
