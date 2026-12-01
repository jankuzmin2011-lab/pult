import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'drivers/android_tv.dart';
import 'drivers/driver.dart';
import 'drivers/lg.dart';
import 'drivers/pjlink.dart';
import 'drivers/samsung.dart';
import 'models.dart';
import 'util/scanner.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Storage.instance.init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Пульт',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.indigo,
      ),
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo),
      home: const HomeScreen(),
    );
  }
}

RemoteDriver createDriver(Device d) {
  switch (d.type) {
    case DeviceType.androidTv:
      return AndroidTvDriver(d);
    case DeviceType.samsung:
      return SamsungDriver(d);
    case DeviceType.lg:
      return LgDriver(d);
    case DeviceType.projector:
      return PjLinkDriver(d);
  }
}

IconData _typeIcon(DeviceType t) => t.isProjector ? Icons.videocam_outlined : Icons.tv;

void _snack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

// =================== Главный экран ===================

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Device> get _devices => Storage.instance.devices;

  Future<void> _add() async {
    final d = await Navigator.of(context).push<Device>(
      MaterialPageRoute(builder: (_) => const AddDeviceScreen()),
    );
    if (d == null) return;
    await Storage.instance.add(d);
    if (!mounted) return;
    setState(() {});
    _open(d);
  }

  void _open(Device d) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => RemoteScreen(device: d)));
  }

  Future<void> _rename(Device d) async {
    final ctrl = TextEditingController(text: d.name);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Название'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('Сохранить')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    d.name = name;
    await Storage.instance.save();
    if (mounted) setState(() {});
  }

  Future<void> _delete(Device d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Удалить «${d.name}»?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Нет')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Удалить')),
        ],
      ),
    );
    if (ok != true) return;
    await Storage.instance.remove(d);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Мой пульт')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Добавить'),
      ),
      body: _devices.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.settings_remote, size: 96),
                    const SizedBox(height: 16),
                    const Text(
                      'Здесь будут твои телевизоры и проекторы.\n\n'
                      'Телефон и техника должны быть подключены к одному Wi-Fi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _add,
                      icon: const Icon(Icons.search),
                      label: const Text('Найти технику'),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              children: [
                for (final d in _devices)
                  Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: Icon(_typeIcon(d.type), size: 36),
                      title: Text(d.name, style: const TextStyle(fontSize: 18)),
                      subtitle: Text('${d.type.title}\n${d.ip}'),
                      isThreeLine: true,
                      onTap: () => _open(d),
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) => v == 'rename' ? _rename(d) : _delete(d),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'rename', child: Text('Переименовать')),
                          PopupMenuItem(value: 'delete', child: Text('Удалить')),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

// =================== Добавление ===================

class AddDeviceScreen extends StatefulWidget {
  const AddDeviceScreen({super.key});

  @override
  State<AddDeviceScreen> createState() => _AddDeviceScreenState();
}

class _AddDeviceScreenState extends State<AddDeviceScreen> {
  bool _scanning = false;
  double _progress = 0;
  String? _error;
  final List<FoundDevice> _found = <FoundDevice>[];

  final _ipCtrl = TextEditingController();
  final _pwdCtrl = TextEditingController();
  DeviceType _type = DeviceType.androidTv;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    _ipCtrl.dispose();
    _pwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    if (_scanning) return;
    setState(() {
      _scanning = true;
      _progress = 0;
      _error = null;
      _found.clear();
    });
    try {
      await scanNetwork(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
        onFound: (d) {
          if (mounted) setState(() => _found.add(d));
        },
      );
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _scanning = false);
  }

  bool _alreadyAdded(String ip) => Storage.instance.devices.any((d) => d.ip == ip);

  Future<String?> _askPassword() {
    _pwdCtrl.clear();
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Пароль проектора'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Если у проектора есть пароль PJLink — введи его. Если не знаешь — просто нажми «Пропустить».'),
            const SizedBox(height: 12),
            TextField(controller: _pwdCtrl, decoration: const InputDecoration(labelText: 'Пароль')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, ''), child: const Text('Пропустить')),
          FilledButton(onPressed: () => Navigator.pop(c, _pwdCtrl.text), child: const Text('Готово')),
        ],
      ),
    );
  }

  Future<void> _finish(String ip, DeviceType type, String name) async {
    final extra = <String, String>{};
    if (type == DeviceType.projector) {
      final pwd = await _askPassword();
      if (pwd == null) return;
      if (pwd.isNotEmpty) extra['password'] = pwd;
    }
    if (!mounted) return;
    Navigator.pop(
      context,
      Device(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
        ip: ip,
        type: type,
        extra: extra,
      ),
    );
  }

  void _addManual() {
    final ip = _ipCtrl.text.trim();
    if (!RegExp(r'^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$').hasMatch(ip)) {
      _snack(context, 'Адрес должен быть таким: 192.168.1.25');
      return;
    }
    final name = _type.isProjector ? 'Проектор' : 'Телевизор';
    _finish(ip, _type, '$name (${ip.split('.').last})');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Добавить устройство')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Поиск в Wi-Fi', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          if (_scanning) ...[
            LinearProgressIndicator(value: _progress),
            const SizedBox(height: 8),
            Text('Ищу… ${(_progress * 100).round()}%'),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ),
          for (final f in _found)
            Card(
              child: ListTile(
                leading: Icon(_typeIcon(f.type), size: 32),
                title: Text(f.name),
                subtitle: Text('${f.type.title}\n${f.ip}'),
                isThreeLine: true,
                trailing: _alreadyAdded(f.ip)
                    ? const Text('уже есть')
                    : const Icon(Icons.add_circle_outline),
                onTap: () => _finish(f.ip, f.type, f.name),
              ),
            ),
          if (!_scanning && _found.isEmpty && _error == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Ничего не нашлось.\n'
                '• Включи телевизор или проектор.\n'
                '• Телефон должен быть в той же Wi-Fi сети.\n'
                '• На iPhone: Настройки → Пульт → включи «Локальная сеть».\n'
                'Потом нажми «Искать снова» или добавь вручную ниже.',
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _scanning ? null : _scan,
            icon: const Icon(Icons.refresh),
            label: const Text('Искать снова'),
          ),
          const Divider(height: 40),
          Text('Добавить вручную', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text(
            'IP-адрес можно посмотреть в самом телевизоре или проекторе: '
            'Настройки → Сеть → Состояние сети (или «Информация»).',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ipCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'IP-адрес',
              hintText: '192.168.1.25',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          const Text('Что это за устройство?'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in DeviceType.values)
                ChoiceChip(
                  label: Text(t.title),
                  selected: _type == t,
                  onSelected: (_) => setState(() => _type = t),
                ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _addManual, child: const Text('Добавить')),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// =================== Пульт ===================

class RemoteScreen extends StatefulWidget {
  const RemoteScreen({super.key, required this.device});
  final Device device;

  @override
  State<RemoteScreen> createState() => _RemoteScreenState();
}

class _RemoteScreenState extends State<RemoteScreen> {
  late final RemoteDriver _driver = createDriver(widget.device);
  final _codeCtrl = TextEditingController();
  bool _sendingCode = false;

  @override
  void initState() {
    super.initState();
    _driver.connect();
  }

  @override
  void dispose() {
    _driver.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _press(RKey k) async {
    HapticFeedback.lightImpact();
    try {
      await _driver.send(k);
    } catch (e) {
      if (mounted) _snack(context, netError(e));
    }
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
      if (mounted) _snack(context, netError(e));
    }
    if (mounted) setState(() => _sendingCode = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.device.name),
        actions: [
          IconButton(
            tooltip: 'Переподключиться',
            onPressed: _reconnect,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ValueListenableBuilder<ConnStatus>(
        valueListenable: _driver.status,
        builder: (context, s, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _StatusCard(status: s, onRetry: _reconnect),
            if (s.state == ConnState.needCode) _codeCard(),
            const SizedBox(height: 12),
            if (widget.device.type.isProjector) _projectorPad() else _tvPad(),
          ],
        ),
      ),
    );
  }

  Widget _codeCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Код с экрана телевизора', style: TextStyle(fontSize: 18)),
            const SizedBox(height: 12),
            TextField(
              controller: _codeCtrl,
              autofocus: true,
              maxLength: 6,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(fontSize: 28, letterSpacing: 8),
              textAlign: TextAlign.center,
              decoration: const InputDecoration(border: OutlineInputBorder(), counterText: ''),
              onSubmitted: (_) => _submitCode(),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _sendingCode ? null : _submitCode,
              child: const Text('Подключить'),
            ),
          ],
        ),
      ),
    );
  }

  bool _has(RKey k) => _driver.supported.contains(k);

  Widget _btn(RKey k, IconData icon, {String? label, Color? color, double size = 64}) {
    if (!_has(k)) return SizedBox(width: size, height: size);
    return _RoundButton(icon: icon, label: label, color: color, size: size, onTap: () => _press(k));
  }

  Widget _tvPad() {
    final cs = Theme.of(context).colorScheme;
    final media = <Widget>[
      for (final e in const [
        (RKey.prev, Icons.skip_previous),
        (RKey.rewind, Icons.fast_rewind),
        (RKey.play, Icons.play_arrow),
        (RKey.pause, Icons.pause),
        (RKey.stop, Icons.stop),
        (RKey.forward, Icons.fast_forward),
        (RKey.next, Icons.skip_next),
      ])
        if (_has(e.$1)) _btn(e.$1, e.$2, size: 56),
    ];
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _btn(RKey.power, Icons.power_settings_new, color: Colors.red.shade700, label: 'Вкл/Выкл'),
            Row(children: [
              _btn(RKey.input, Icons.input, label: 'Вход'),
              const SizedBox(width: 12),
              _btn(RKey.settings, Icons.settings, label: 'Настр.'),
            ]),
          ],
        ),
        const SizedBox(height: 20),
        // Крестовина
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: cs.surfaceContainerHigh, shape: BoxShape.circle),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _btn(RKey.up, Icons.keyboard_arrow_up),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _btn(RKey.left, Icons.keyboard_arrow_left),
                  const SizedBox(width: 8),
                  _btn(RKey.ok, Icons.circle, label: 'OK', color: cs.primary, size: 80),
                  const SizedBox(width: 8),
                  _btn(RKey.right, Icons.keyboard_arrow_right),
                ],
              ),
              _btn(RKey.down, Icons.keyboard_arrow_down),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _btn(RKey.back, Icons.arrow_back, label: 'Назад'),
            _btn(RKey.home, Icons.home, label: 'Домой'),
            _btn(RKey.menu, Icons.menu, label: 'Меню'),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Pill(title: 'Громкость', children: [
              _btn(RKey.volUp, Icons.add),
              _btn(RKey.mute, Icons.volume_off, size: 52),
              _btn(RKey.volDown, Icons.remove),
            ]),
            if (_has(RKey.chUp))
              _Pill(title: 'Канал', children: [
                _btn(RKey.chUp, Icons.keyboard_arrow_up),
                const SizedBox(height: 52),
                _btn(RKey.chDown, Icons.keyboard_arrow_down),
              ]),
          ],
        ),
        const SizedBox(height: 20),
        Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: media),
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            if (_has(RKey.youtube))
              FilledButton.tonalIcon(
                onPressed: () => _press(RKey.youtube),
                icon: const Icon(Icons.smart_display),
                label: const Text('YouTube'),
              ),
            if (_has(RKey.netflix))
              FilledButton.tonalIcon(
                onPressed: () => _press(RKey.netflix),
                icon: const Icon(Icons.movie),
                label: const Text('Netflix'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _wide(String text, IconData icon, RKey k, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SizedBox(
        height: 60,
        child: FilledButton.icon(
          style: color == null ? null : FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white),
          onPressed: () => _press(k),
          icon: Icon(icon),
          label: Text(text, style: const TextStyle(fontSize: 18)),
        ),
      ),
    );
  }

  Widget _projectorPad() {
    final title = Theme.of(context).textTheme.titleMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _wide('Включить', Icons.power_settings_new, RKey.powerOn, color: Colors.green.shade700),
        _wide('Выключить', Icons.power_off, RKey.powerOff, color: Colors.red.shade700),
        const SizedBox(height: 16),
        Text('Картинка', style: title),
        Row(children: [
          Expanded(child: _wide('Скрыть', Icons.visibility_off, RKey.picMuteOn)),
          const SizedBox(width: 12),
          Expanded(child: _wide('Показать', Icons.visibility, RKey.picMuteOff)),
        ]),
        const SizedBox(height: 16),
        Text('Вход (откуда картинка)', style: title),
        _wide('HDMI 1', Icons.settings_input_hdmi, RKey.hdmi1),
        _wide('HDMI 2', Icons.settings_input_hdmi, RKey.hdmi2),
        _wide('Компьютер (VGA)', Icons.computer, RKey.pc),
        const SizedBox(height: 16),
        const Text(
          'Проектор на Android (например, Xiaomi, Wanbo, Formovie)? '
          'Удали его и добавь как «Xiaomi / Android TV» — тогда будут все кнопки пульта.',
          style: TextStyle(fontSize: 13),
        ),
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status, required this.onRetry});
  final ConnStatus status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    late final IconData icon;
    late final Color color;
    late final String title;
    switch (status.state) {
      case ConnState.idle:
        icon = Icons.link_off;
        color = cs.outline;
        title = 'Не подключено';
      case ConnState.connecting:
        icon = Icons.sync;
        color = cs.primary;
        title = 'Подключаюсь…';
      case ConnState.waitingApproval:
        icon = Icons.tv;
        color = Colors.amber;
        title = 'Подтверди на телевизоре';
      case ConnState.needCode:
        icon = Icons.pin;
        color = Colors.amber;
        title = 'Нужен код';
      case ConnState.connected:
        icon = Icons.check_circle;
        color = Colors.green;
        title = 'Подключено';
      case ConnState.error:
        icon = Icons.error_outline;
        color = cs.error;
        title = 'Не получилось';
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            if (status.state == ConnState.connecting)
              const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3))
            else
              Icon(icon, color: color, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 16, color: color, fontWeight: FontWeight.bold)),
                  if (status.message.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(status.message),
                  ],
                ],
              ),
            ),
            if (status.state == ConnState.error || status.state == ConnState.idle)
              TextButton(onPressed: onRetry, child: const Text('Подключиться')),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.onTap,
    this.label,
    this.color,
    this.size = 64,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? label;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = color ?? cs.surfaceContainerHighest;
    final fg = color == null ? cs.onSurface : Colors.white;
    return Material(
      color: bg,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: label == null || label == 'OK'
              ? Center(
                  child: label == 'OK'
                      ? Text('OK', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: fg))
                      : Icon(icon, color: fg, size: size * 0.45),
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: fg, size: size * 0.38),
                    Text(label!, style: TextStyle(fontSize: 10, color: fg)),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(title, style: TextStyle(color: cs.onSurfaceVariant)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(40),
          ),
          child: Column(children: [
            for (final c in children) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: c),
          ]),
        ),
      ],
    );
  }
}
