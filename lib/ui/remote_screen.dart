// Экран пульта: вкладки «Пульт» и «Приколы».
import 'package:flutter/material.dart';

import '../drivers/driver.dart';
import '../drivers/phone_driver.dart';
import '../fun/fun.dart';
import '../models.dart';
import 'drivers_factory.dart';
import 'fun_panel.dart';
import 'kit.dart';
import 'pads.dart';
import 'phone_pad.dart';

class RemoteScreen extends StatefulWidget {
  const RemoteScreen({super.key, required this.device});
  final Device device;

  @override
  State<RemoteScreen> createState() => _RemoteScreenState();
}

class _RemoteScreenState extends State<RemoteScreen> {
  late final RemoteDriver _driver = createDriver(widget.device);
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
    _driver.connect();
  }

  void _onStatus() {
    final s = _driver.status.value.state;
    if (s == _prev) return;
    _prev = s;
    if (s == ConnState.connected) {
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
    _driver.status.removeListener(_onStatus);
    _runner.dispose();
    _driver.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _press(RKey k) async {
    try {
      await _driver.send(k);
    } catch (e) {
      if (mounted) snack(context, netError(e));
    }
  }

  Future<void> _askPassword() async {
    final pwd = await askText(context, 'Пароль проектора',
        'Он в меню проектора: Сеть → пароль (часто admin)');
    if (pwd == null) return;
    widget.device.extra['password'] = pwd;
    await Storage.instance.save();
    _reconnect();
  }

  void _reconnect() {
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
            const Text('Код с экрана телевизора', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(
              controller: _codeCtrl,
              autofocus: true,
              maxLength: 6,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(fontSize: 30, letterSpacing: 10, fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
              decoration: const InputDecoration(counterText: ''),
              onSubmitted: (_) => _submitCode(),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _sendingCode ? null : _submitCode,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: const Text('Подключить', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.device;
    final drv = _driver;
    if (drv is PhoneDriver) {
      return Scaffold(
        appBar: AppBar(
          title: Text('📱 ${d.name}', overflow: TextOverflow.ellipsis),
          actions: [IconButton(onPressed: _reconnect, icon: const Icon(Icons.refresh))],
        ),
        body: ValueListenableBuilder<ConnStatus>(
          valueListenable: drv.status,
          builder: (context, s, _) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
            children: [
              StatusBanner(status: s, onRetry: _reconnect),
              PhonePad(driver: drv),
            ],
          ),
        ),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${d.emoji} ${d.name}', overflow: TextOverflow.ellipsis),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Chip(
                label: Text(d.via, style: const TextStyle(fontSize: 12)),
                backgroundColor: Pal.card2,
                side: BorderSide.none,
                visualDensity: VisualDensity.compact,
              ),
            ),
            IconButton(tooltip: 'Переподключиться', onPressed: _reconnect, icon: const Icon(Icons.refresh)),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: '🎮 Пульт'),
              Tab(text: '😂 Приколы'),
            ],
          ),
        ),
        body: ValueListenableBuilder<ConnStatus>(
          valueListenable: _driver.status,
          builder: (context, s, _) => TabBarView(
            children: [
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  StatusBanner(status: s, onRetry: _reconnect),
                  if (s.state == ConnState.error && _driver.needsPassword)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: WideBtn(text: 'Ввести пароль', emoji: '🔑', color: Pal.orange, onTap: _askPassword),
                    ),
                  if (s.state == ConnState.needCode) _codeCard(),
                  const SizedBox(height: 14),
                  if (d.isProjector)
                    ProjectorPad(driver: _driver, press: _press)
                  else
                    TvPad(driver: _driver, press: _press),
                  AllButtons(driver: _driver),
                ],
              ),
              FunPanel(driver: _driver, runner: _runner),
            ],
          ),
        ),
      ),
    );
  }
}
