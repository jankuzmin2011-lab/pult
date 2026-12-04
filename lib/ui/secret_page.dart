// Секретная вкладка (открывается стилем «Ультра хакер»):
// турбо-кнопка, таймер-бомба, макросы, сканер кодов и «стелс-экран».
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../drivers/driver.dart';
import '../drivers/ir_driver.dart';
import '../fun/fun.dart';
import '../models.dart';
import '../util/phone.dart';
import 'drivers_factory.dart';
import 'kit.dart';

class SecretPage extends StatefulWidget {
  const SecretPage({super.key});

  @override
  State<SecretPage> createState() => _SecretPageState();
}

class _SecretPageState extends State<SecretPage> {
  Device? _device;
  RemoteDriver? _driver;
  FunRunner? _runner;
  List<String> _buttons = const [];

  // турбо
  String? _turboBtn;
  int _turboCount = 10;
  int _turboSpeed = 1;
  int _turboRun = 0;
  int _turboLeft = 0;

  // таймер-бомба
  int _bombAction = 0;
  int _bombDelay = 1;
  Timer? _bomb;
  DateTime? _bombAt;
  Timer? _tick;

  // сканер
  int _scan = 0;
  int _scanRun = 0;
  bool _scanning = false;

  static const _speeds = [150, 400, 900];
  static const _delays = [10, 30, 60, 300];
  static const _actions = ['Вирус', 'Ложное выключение', 'Ловушка-стоп-кадр', 'Будильник', 'Выключить'];

  List<Device> get _projectors => Storage.instance.devices.where((d) => d.isProjector).toList();

  /// Добавили или удалили устройство — обновиться (и выбрать проектор, если ещё не выбран).
  void _changed() {
    if (!mounted) return;
    final list = _projectors;
    final d = _device;
    if ((d == null || !list.any((x) => x.id == d.id)) && list.isNotEmpty) {
      _select(list.first);
    } else {
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    Storage.instance.rev.addListener(_changed);
    final list = _projectors;
    if (list.isNotEmpty) {
      final last = Storage.instance.lastDeviceId;
      final d = list.firstWhere((d) => d.id == last, orElse: () => list.first);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _select(d);
      });
    }
  }

  Future<void> _select(Device d) async {
    _stopAll();
    _runner?.dispose();
    if (_device != null) DriverPool.release(_device!);
    _device = d;
    final drv = DriverPool.acquire(d);
    _driver = drv;
    _runner = FunRunner(drv);
    _buttons = const [];
    _scan = 0;
    setState(() {});
    await drv.ensureConnected();
    if (!mounted || _driver != drv) return;
    setState(() {
      _buttons = drv.namedButtons;
      _turboBtn = _buttons.isEmpty ? null : _buttons.first;
    });
  }

  void _stopAll() {
    _turboRun++;
    _scanRun++;
    _scanning = false;
    _turboLeft = 0;
    _bomb?.cancel();
    _tick?.cancel();
    _bomb = null;
    _bombAt = null;
  }

  @override
  void dispose() {
    Storage.instance.rev.removeListener(_changed);
    _stopAll();
    _runner?.dispose();
    if (_device != null) DriverPool.release(_device!);
    super.dispose();
  }

  // ---------- турбо ----------

  Future<void> _turbo() async {
    final b = _turboBtn;
    final drv = _driver;
    if (b == null || drv == null) return;
    if (_turboLeft > 0) {
      setState(() => _stopAll());
      return;
    }
    final my = ++_turboRun;
    for (var i = 0; i < _turboCount; i++) {
      if (my != _turboRun || !mounted) return;
      setState(() => _turboLeft = _turboCount - i);
      await drv.pressNamed(b);
      await Future<void>.delayed(Duration(milliseconds: _speeds[_turboSpeed]));
    }
    if (mounted && my == _turboRun) setState(() => _turboLeft = 0);
  }

  // ---------- таймер-бомба ----------

  void _arm() {
    if (_bomb != null) {
      setState(() => _stopAll());
      return;
    }
    final secs = _delays[_bombDelay];
    _bombAt = DateTime.now().add(Duration(seconds: secs));
    _bomb = Timer(Duration(seconds: secs), _boom);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    Haptics.medium();
    setState(() {});
  }

  Future<void> _boom() async {
    _tick?.cancel();
    _bomb = null;
    _bombAt = null;
    if (mounted) setState(() {});
    HapticFeedback.heavyImpact();
    final drv = _driver;
    final r = _runner;
    if (drv == null || r == null) return;
    final name = _actions[_bombAction];
    if (name == 'Выключить') {
      try {
        await drv.send(drv.supported.contains(RKey.powerOff) ? RKey.powerOff : RKey.power);
      } catch (_) {}
      return;
    }
    for (final t in funTricks) {
      if (t.title == name && t.available(r)) {
        unawaited(r.start(t));
        return;
      }
    }
  }

  String get _countdown {
    final at = _bombAt;
    if (at == null) return '';
    final left = at.difference(DateTime.now()).inSeconds.clamp(0, 99999).toInt();
    return '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}';
  }

  // ---------- макрос ----------

  List<String> get _macro {
    final m = _device?.extra['macro'] ?? '';
    return m.isEmpty ? <String>[] : m.split('|');
  }

  Future<void> _saveMacro(List<String> steps) async {
    final d = _device;
    if (d == null) return;
    d.extra['macro'] = steps.join('|');
    await Storage.instance.save();
    if (mounted) setState(() {});
  }

  Future<void> _addStep() async {
    final pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Pal.sheet,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Pal.r(28)))),
      builder: (c) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(c).size.height * 0.6,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Добавить шаг', style: T.title),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final b in [..._buttons, '⏱ пауза'])
                    ActionChip(label: Text(b.startsWith('⏱') ? b : irLabel(b)), onPressed: () => Navigator.pop(c, b)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (pick != null) await _saveMacro([..._macro, pick]);
  }

  Future<void> _playMacro() async {
    final drv = _driver;
    if (drv == null) return;
    Haptics.medium();
    for (final step in _macro) {
      if (!mounted) return;
      if (step.startsWith('⏱')) {
        await Future<void>.delayed(const Duration(seconds: 2));
      } else {
        await drv.pressNamed(step);
        await Future<void>.delayed(const Duration(milliseconds: 600));
      }
    }
  }

  // ---------- сканер ----------

  Future<void> _scanSend() async {
    final drv = _driver;
    if (drv == null || _buttons.isEmpty) return;
    Haptics.tap();
    await drv.pressNamed(_buttons[_scan]);
  }

  Future<void> _scanAuto() async {
    if (_buttons.isEmpty) return;
    final my = ++_scanRun;
    setState(() => _scanning = true);
    while (my == _scanRun && mounted) {
      await _scanSend();
      await Future<void>.delayed(const Duration(milliseconds: 2200));
      if (my != _scanRun || !mounted) break;
      setState(() => _scan = (_scan + 1) % _buttons.length);
    }
  }

  // ---------- UI ----------

  Widget _chips(List<String> labels, int value, ValueChanged<int> onChanged) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < labels.length; i++)
            ChoiceChip(
              label: Text(labels[i]),
              selected: i == value,
              showCheckmark: false,
              onSelected: (_) {
                Haptics.select();
                onChanged(i);
              },
            ),
        ],
      );

  Widget _card(String title, IconData icon, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Glass(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Icon(icon, color: Pal.accentLight, size: 22),
                const SizedBox(width: 10),
                Text(title, style: T.headline),
              ]),
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final list = _projectors;
    final scanning = _scanning;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),
        children: [
          LargeHeader(title: 'Секрет'),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Glass(child: Text('Добавьте проектор во вкладке «Проекторы»', style: T.sub)),
            )
          else ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final d in list)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(d.name),
                        selected: d.id == _device?.id,
                        showCheckmark: false,
                        onSelected: (_) => _select(d),
                      ),
                    ),
                ],
              ),
            ),
            _card('Турбо-кнопка', Icons.bolt_rounded, [
              if (_buttons.isEmpty)
                Text('Загружаю кнопки…', style: T.sub)
              else
                DropdownButton<String>(
                  value: _turboBtn,
                  isExpanded: true,
                  dropdownColor: Pal.sheet,
                  items: [for (final b in _buttons) DropdownMenuItem(value: b, child: Text(irLabel(b)))],
                  onChanged: (v) => setState(() => _turboBtn = v),
                ),
              const SizedBox(height: 10),
              _chips(const ['×5', '×10', '×20', '×50'], const [5, 10, 20, 50].indexOf(_turboCount),
                  (i) => setState(() => _turboCount = const [5, 10, 20, 50][i])),
              const SizedBox(height: 8),
              _chips(const ['Быстро', 'Средне', 'Медленно'], _turboSpeed, (i) => setState(() => _turboSpeed = i)),
              const SizedBox(height: 12),
              WideBtn(
                text: _turboLeft > 0 ? 'Стоп ($_turboLeft)' : 'Пуск',
                icon: _turboLeft > 0 ? Icons.stop_rounded : Icons.play_arrow_rounded,
                color: _turboLeft > 0 ? Pal.red : Pal.brand,
                onTap: _turbo,
              ),
            ]),
            _card('Таймер-бомба', Icons.timer_rounded, [
              _chips(_actions, _bombAction, (i) => setState(() => _bombAction = i)),
              const SizedBox(height: 8),
              _chips(const ['10 с', '30 с', '1 мин', '5 мин'], _bombDelay, (i) => setState(() => _bombDelay = i)),
              const SizedBox(height: 12),
              WideBtn(
                text: _bomb != null ? 'Отменить · $_countdown' : 'Завести',
                icon: _bomb != null ? Icons.close_rounded : Icons.alarm_add_rounded,
                color: _bomb != null ? Pal.red : Pal.brand,
                onTap: _arm,
              ),
            ]),
            _card('Макрос', Icons.playlist_play_rounded, [
              if (_macro.isEmpty)
                Text('Пусто', style: T.sub)
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i < _macro.length; i++)
                      InputChip(
                        label: Text('${i + 1}. ${_macro[i].startsWith('⏱') ? 'пауза' : irLabel(_macro[i])}'),
                        onDeleted: () => _saveMacro([..._macro]..removeAt(i)),
                      ),
                  ],
                ),
              const SizedBox(height: 12),
              pair(
                WideBtn(text: 'Шаг', icon: Icons.add_rounded, onTap: _buttons.isEmpty ? () {} : _addStep),
                WideBtn(text: 'Пуск', icon: Icons.play_arrow_rounded, color: Pal.brand, onTap: _macro.isEmpty ? () {} : _playMacro),
              ),
            ]),
            _card('Сканер кодов', Icons.radar_rounded, [
              if (_buttons.isEmpty)
                Text('Загружаю…', style: T.sub)
              else ...[
                Center(child: Text(irLabel(_buttons[_scan]), style: T.title)),
                Center(child: Text('${_scan + 1} / ${_buttons.length}', style: T.sub)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    KeyBtn(
                      icon: Icons.chevron_left_rounded,
                      size: 52,
                      onTap: () => setState(() => _scan = (_scan - 1 + _buttons.length) % _buttons.length),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: WideBtn(text: 'Отправить', icon: Icons.send_rounded, color: Pal.brand, onTap: _scanSend)),
                    const SizedBox(width: 10),
                    KeyBtn(
                      icon: Icons.chevron_right_rounded,
                      size: 52,
                      onTap: () => setState(() => _scan = (_scan + 1) % _buttons.length),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                WideBtn(
                  text: scanning ? 'Стоп' : 'Авто-перебор',
                  icon: scanning ? Icons.stop_rounded : Icons.autorenew_rounded,
                  onTap: () {
                    if (scanning) {
                      setState(() {
                        _scanRun++;
                        _scanning = false;
                      });
                    } else {
                      _scanAuto();
                    }
                  },
                ),
              ],
            ]),
            _card('Стелс', Icons.visibility_off_rounded, [
              WideBtn(
                text: 'Чёрный экран телефона',
                icon: Icons.dark_mode_rounded,
                onTap: () => Navigator.of(context).push(
                  PageRouteBuilder<void>(pageBuilder: (_, __, ___) => const StealthScreen(), transitionDuration: Duration.zero),
                ),
              ),
            ]),
          ],
        ],
      ),
    );
  }
}

/// Телефон выглядит выключенным, а приколы продолжают работать. Выход — тройное касание.
class StealthScreen extends StatefulWidget {
  const StealthScreen({super.key});

  @override
  State<StealthScreen> createState() => _StealthScreenState();
}

class _StealthScreenState extends State<StealthScreen> {
  int _taps = 0;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    Phone.keepScreenOn(true);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    Phone.keepScreenOn(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        final now = DateTime.now();
        _taps = now.difference(_last) < const Duration(milliseconds: 600) ? _taps + 1 : 1;
        _last = now;
        if (_taps >= 3) Navigator.pop(context);
      },
      child: const ColoredBox(color: Colors.black, child: SizedBox.expand()),
    );
  }
}
