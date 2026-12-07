import 'dart:async';

// Экран пульта: вкладки «Пульт» и «Приколы».
import 'package:flutter/material.dart';

import '../drivers/driver.dart';
import '../drivers/ir_driver.dart';
import '../drivers/phone_driver.dart';
import '../fun/fun.dart';
import '../models.dart';
import '../util/hw_keys.dart';
import '../util/quick_power.dart';
import 'drivers_factory.dart';
import 'fun_panel.dart';
import 'ir_calibrate.dart';
import 'kit.dart';
import 'pads.dart';
import 'phone_pad.dart';
import 'touchpad.dart';

class RemoteScreen extends StatefulWidget {
  const RemoteScreen({super.key, required this.device, this.initialTab = 0});
  final Device device;

  /// 0 — пульт, 1 — приколы.
  final int initialTab;

  @override
  State<RemoteScreen> createState() => _RemoteScreenState();
}

class _RemoteScreenState extends State<RemoteScreen> {
  late final RemoteDriver _driver = DriverPool.acquire(widget.device);
  late int _tab = widget.initialTab;
  late final FunRunner _runner = FunRunner(_driver)
    ..onStart = (t) => Storage.instance.log(t.emoji, '${t.title} • ${widget.device.name}');
  final _codeCtrl = TextEditingController();
  bool _sendingCode = false;

  ConnState? _prev;

  @override
  void initState() {
    super.initState();
    Storage.instance.lastDeviceId = widget.device.id;
    _driver.status.addListener(_onStatus);
    _prev = _driver.st;
    if (_driver.st != ConnState.connected) {
      _driver.connect();
    } else {
      QuickPower.remember(widget.device, _driver);
    }
    if (Storage.instance.volumeKeys && _driver is! PhoneDriver) HwKeys.volume(_onVolumeKey);
  }

  // ---- кнопки громкости телефона ----
  final ValueNotifier<int> _hud = ValueNotifier<int>(0);
  Timer? _hudT;
  bool _volBusy = false;

  void _showHud(int v) {
    _hud.value = v;
    _hudT?.cancel();
    _hudT = Timer(const Duration(milliseconds: 1100), () => _hud.value = 0);
  }

  // ---- «Встряхни» ----
  bool _shake = false;
  bool _shakeHidden = false;

  void _toggleShake() {
    setState(() => _shake = !_shake);
    HwKeys.shake(_shake ? _onShake : null);
    Haptics.medium();
    if (_shake) {
      snack(context, widget.device.isProjector ? 'Встряхните телефон — экран погаснет' : 'Встряхните телефон — звук выключится');
    }
  }

  Future<void> _onShake() async {
    Haptics.medium();
    final drv = _driver;
    final canHide = drv.supported.contains(RKey.picMuteOn) || drv.supported.contains(RKey.blank);
    if (widget.device.isProjector && canHide) {
      _shakeHidden = !_shakeHidden;
      _showHud(_shakeHidden ? 2 : 3);
      await _press(_shakeHidden ? RKey.picMuteOn : RKey.picMuteOff);
    } else {
      _showHud(4);
      await _press(RKey.mute);
    }
  }

  Future<void> _onVolumeKey(int dir) async {
    _showHud(dir);
    Haptics.select();
    if (_volBusy) return; // удержание кнопки: не копим очередь
    _volBusy = true;
    try {
      await _press(dir > 0 ? RKey.volUp : RKey.volDown);
    } finally {
      _volBusy = false;
    }
  }

  void _onStatus() {
    final s = _driver.status.value.state;
    if (s == _prev) return;
    _prev = s;
    if (mounted) setState(() {});
    if (s == ConnState.connected) {
      QuickPower.remember(widget.device, _driver);
      Haptics.success();
      Storage.instance.log('🔗', 'Подключено: ${widget.device.name}');
    } else if (s == ConnState.error) {
      Haptics.error();
    } else if (s == ConnState.waitingApproval || s == ConnState.needCode) {
      Haptics.medium();
    }
  }

  @override
  void dispose() {
    HwKeys.volume(null);
    if (_shake) HwKeys.shake(null);
    _hudT?.cancel();
    _hud.dispose();
    _driver.status.removeListener(_onStatus);
    _runner.dispose();
    DriverPool.release(widget.device);
    _codeCtrl.dispose();
    super.dispose();
  }

  // ---- секретный код: ↑ ↑ ↓ ↓ ← → ← → (кнопками крестовины или свайпами на тачпаде) ----
  static const List<RKey> _konami = [
    RKey.up, RKey.up, RKey.down, RKey.down, RKey.left, RKey.right, RKey.left, RKey.right,
  ];
  final List<RKey> _seq = <RKey>[];

  void _track(RKey k) {
    _seq.add(k);
    if (_seq.length > _konami.length) _seq.removeAt(0);
    if (_seq.length != _konami.length) return;
    for (var i = 0; i < _konami.length; i++) {
      if (_seq[i] != _konami[i]) return;
    }
    _seq.clear();
    unlockSecret(context);
  }

  /// Нажатие с кнопок крестовины/пульта (учитывается в секретном коде).
  Future<void> _press(RKey k) async {
    _track(k);
    await _send(k);
  }

  /// Нажатие без учёта в коде (тачпад шлёт по несколько стрелок за один свайп).
  Future<void> _send(RKey k) async {
    final drv = _driver;
    final backup = IrFallback.brandOf(widget.device) != null && widget.device.type != DeviceType.ir;
    // Проектор не на связи по Wi-Fi (выключен / другая сеть) — сразу ИК.
    if (backup && drv.st != ConnState.connected && await IrFallback.send(widget.device, k)) {
      if (mounted) snack(context, 'Отправлено по ИК');
      return;
    }
    try {
      await drv.send(k);
    } catch (e) {
      if (backup && await IrFallback.send(widget.device, k)) {
        if (mounted) snack(context, 'Wi-Fi не ответил — отправил по ИК');
        return;
      }
      if (mounted) snack(context, netError(e));
    }
  }

  Future<void> _irPowerOn() async {
    Haptics.medium();
    final ok = await IrFallback.send(widget.device, RKey.power);
    if (!mounted) return;
    snack(context, ok ? 'Включаю по ИК… Подождите 30 секунд и нажмите «Повторить»' : 'В телефоне нет ИК-передатчика');
  }

  Future<void> _askPassword() async {
    final pwd = await askText(context, 'Пароль проектора',
        'Пароль');
    if (pwd == null) return;
    widget.device.extra['password'] = pwd;
    await Storage.instance.save();
    _reconnect();
  }

  void _reconnect() {
    Haptics.tap();
    _driver.setState(ConnState.idle);
    _driver.connect();
  }

  Future<void> _submitCode() async {
    setState(() => _sendingCode = true);
    try {
      await _driver.submitCode(_codeCtrl.text);
      _codeCtrl.clear();
    } catch (e) {
      if (mounted) snack(context, netError(e));
    }
    if (mounted) setState(() => _sendingCode = false);
  }

  Widget _codeCard() {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Box(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Код с экрана телевизора', style: T.headline),
            const SizedBox(height: 12),
            TextField(
              controller: _codeCtrl,
              autofocus: true,
              maxLength: 6,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(fontSize: 30, letterSpacing: 10, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
              decoration: fieldDecoration('').copyWith(counterText: ''),
              onSubmitted: (_) => _submitCode(),
            ),
            const SizedBox(height: 12),
            WideBtn(text: _sendingCode ? 'Подключаю…' : 'Подключить', color: Pal.brand, onTap: _sendingCode ? () {} : _submitCode),
          ],
        ),
      ),
    );
  }

  Widget _header(ConnStatus s) {
    final d = widget.device;
    late final Color dot;
    late final String text;
    switch (s.state) {
      case ConnState.connected:
        dot = Pal.green;
        text = 'Подключено · ${_driver.via}';
      case ConnState.connecting:
        dot = Pal.accentLight;
        text = 'Подключаюсь…';
      case ConnState.error:
        dot = Pal.red;
        text = 'Нет связи';
      case ConnState.waitingApproval:
      case ConnState.needCode:
        dot = Pal.orange;
        text = 'Ждёт подтверждения';
      case ConnState.idle:
        dot = Pal.muted;
        text = 'Не подключено';
    }
    return GlassLayer(
      child: Row(
        children: [
          GlassIconButton(icon: Icons.arrow_back_ios_new_rounded, size: 44, onTap: () => Navigator.maybePop(context)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.headline),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(width: 7, height: 7, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.caption)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (_driver is! PhoneDriver) ...[
            GlassIconButton(
              icon: Icons.vibration_rounded,
              size: 44,
              tint: _shake ? Pal.accentLight : null,
              onTap: _toggleShake,
            ),
            const SizedBox(width: 10),
          ],
          GlassIconButton(icon: Icons.refresh_rounded, size: 44, onTap: _reconnect),
        ],
      ),
    );
  }

  Widget _variantChip(IrDriver drv) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Center(
        child: Pressable(
          onTap: () async {
            await drv.nextVariant();
            if (mounted) setState(() {});
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: Pal.surface, borderRadius: BorderRadius.circular(Pal.r(20)), border: Border.all(color: Pal.line)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.sync_rounded, size: 18, color: Pal.accentLight),
                const SizedBox(width: 6),
                Flexible(
                  child: Text('Не реагирует? Код ${drv.variant + 1} из ${drv.variantCount}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Pal.text)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusArea(ConnStatus s) {
    if (s.state == ConnState.connected) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatusBanner(status: s, onRetry: _reconnect),
        if (s.state == ConnState.error && IrFallback.brandOf(widget.device) != null && widget.device.type != DeviceType.ir)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: WideBtn(
              text: 'Включить по ИК',
              icon: Icons.power_settings_new_rounded,
              color: Pal.green,
              onTap: _irPowerOn,
            ),
          ),
        if (s.state == ConnState.error && _driver.needsPassword)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: WideBtn(text: 'Ввести пароль', icon: Icons.key_rounded, color: Pal.orange, onTap: _askPassword),
          ),
        if (s.state == ConnState.needCode) _codeCard(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.device;
    final drv = _driver;
    Widget status() => ValueListenableBuilder<ConnStatus>(
          valueListenable: drv.status,
          builder: (context, s, _) => _statusArea(s),
        );
    return Scaffold(
      body: Stack(
        children: [
          AppBackground(
        tint: Color.lerp(deviceTint(d), Colors.black, 0.35),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                child: ValueListenableBuilder<ConnStatus>(
                  valueListenable: drv.status,
                  builder: (context, s, _) => _header(s),
                ),
              ),
              if (drv is! PhoneDriver)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: GlassLayer(
                    child: GlassSegmented(
                      labels: const ['Пульт', 'Приколы', 'Тачпад', 'Звук'],
                      index: _tab,
                      onChanged: (i) => setState(() => _tab = i),
                    ),
                  ),
                ),
              Expanded(
                child: drv is PhoneDriver
                    ? ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                        children: [status(), const SizedBox(height: 14), PhonePad(driver: drv)],
                      )
                    : IndexedStack(
                        index: _tab,
                        children: [
                          for (final (i, page) in [
                          ListView(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                            children: [
                              if (deviceRender(d) != null) ...[
                                DeviceStage(device: d, height: 128),
                                const SizedBox(height: 10),
                              ],
                              status(),
                              const SizedBox(height: 20),
                              if (drv is IrDriver && drv.needsSetup) IrSetupCard(driver: drv, onDone: () => setState(() {})),
                              if (drv is IrDriver && drv.variantCount > 1 && d.extra['irKind'] != 'projector') _variantChip(drv),
                              _Pad(device: d, driver: drv, press: _press, state: drv.st),
                              AllButtons(driver: drv),
                            ],
                          ),
                          FunPanel(driver: drv, runner: _runner),
                          ListView(
                            // свайпы — для тачпада, а не для прокрутки
                            physics: const NeverScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
                            children: [TouchPad(driver: drv, press: _send, onSwipe: _track)],
                          ),
                          ListView(
                            physics: const NeverScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                            children: [VolumeKnob(driver: drv, send: _press)],
                          ),
                          ].indexed)
                            // неактивные вкладки «спят», активная плавно проявляется
                            TickerMode(enabled: i == _tab, child: TabReveal(active: i == _tab, child: page)),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 6,
            left: 0,
            right: 0,
            child: IgnorePointer(child: Center(child: _VolumeHud(hud: _hud))),
          ),
        ],
      ),
    );
  }
}

/// Плашка «Громкость +/−», когда жмёте боковые кнопки телефона.
class _VolumeHud extends StatelessWidget {
  const _VolumeHud({required this.hud});
  final ValueNotifier<int> hud;

  static IconData _icon(int v) => switch (v) {
        1 => Icons.volume_up_rounded,
        -1 => Icons.volume_down_rounded,
        2 => Icons.visibility_off_rounded,
        3 => Icons.visibility_rounded,
        4 => Icons.volume_off_rounded,
        _ => Icons.circle,
      };

  static String _text(int v) => switch (v) {
        1 => 'Громче',
        -1 => 'Тише',
        2 => 'Экран скрыт',
        3 => 'Экран вернулся',
        4 => 'Звук',
        _ => '',
      };

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: hud,
      builder: (context, v, _) {
        final on = v != 0;
        return AnimatedSlide(
          offset: on ? Offset.zero : const Offset(0, -1.4),
          duration: const Duration(milliseconds: 320),
          curve: on ? Curves.easeOutCubic : Curves.easeInCubic,
          child: AnimatedOpacity(
            opacity: on ? 1 : 0,
            duration: const Duration(milliseconds: 220),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Pal.dark ? const Color(0xF0222327) : const Color(0xF7FFFFFF),
                borderRadius: BorderRadius.circular(Pal.r(24)),
                border: Border.all(color: Pal.line, width: 0.7),
                boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 20, offset: Offset(0, 8))],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_icon(v), color: Pal.accentLight, size: 20),
                  const SizedBox(width: 8),
                  Text(_text(v), maxLines: 1, style: T.body.copyWith(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Кнопки пульта перерисовываются только когда меняется состояние связи,
/// а не на каждое сообщение — так легче для телефона.
class _Pad extends StatelessWidget {
  const _Pad({required this.device, required this.driver, required this.press, required this.state});
  final Device device;
  final RemoteDriver driver;
  final KeyPress press;
  final ConnState state;

  @override
  Widget build(BuildContext context) {
    return device.isProjector ? ProjectorPad(driver: driver, press: press) : TvPad(driver: driver, press: press);
  }
}
