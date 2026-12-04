// Настройка ИК-пульта: выбор марки, проверка вариантов, автоподбор.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../ir/ir.dart';
import '../models.dart';
import '../util/scanner.dart';
import 'kit.dart';

const List<String> _popularTv = [
  'Xiaomi', 'Samsung', 'LG', 'Sony', 'Philips', 'TCL', 'Hisense', 'Panasonic', 'Toshiba', 'Sharp', 'Haier', 'Thomson',
];
const List<String> _popularPj = [
  'Epson', 'NEC', 'BenQ', 'Optoma', 'Acer', 'ViewSonic', 'Sony', 'Panasonic', 'Hitachi', 'InFocus', 'Canon', 'Vivitek',
];

Device _irDevice(IrRemote r) => Device(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: '${r.brand} ${r.kind == 'tv' ? 'ТВ' : 'проектор'}',
      ip: '',
      type: DeviceType.ir,
      extra: {'irRemote': r.id, 'irKind': r.kind},
    );

class IrSetupScreen extends StatefulWidget {
  const IrSetupScreen({super.key});

  @override
  State<IrSetupScreen> createState() => _IrSetupScreenState();
}

class _IrSetupScreenState extends State<IrSetupScreen> {
  String _kind = 'tv';
  List<String> _brands = const [];
  String _query = '';
  bool? _hasIr;

  @override
  void initState() {
    super.initState();
    NetScan.instance.scan();
    _load();
    IrBlaster.available().then((v) {
      if (mounted) setState(() => _hasIr = v);
    });
  }

  Future<void> _load() async {
    final b = await IrDatabase.brands(_kind);
    if (mounted) setState(() => _brands = b);
  }

  Future<void> _open(String brand) async {
    final d = await Navigator.of(context).push<Device>(
      MaterialPageRoute(builder: (_) => IrTestScreen(kind: _kind, brand: brand)),
    );
    if (d != null && mounted) Navigator.pop(context, d);
  }

  /// Подсказки марки по технике, найденной в Wi-Fi.
  List<(String, String)> _hints(List<FoundDevice> found) {
    final out = <(String, String)>{};
    for (final f in found) {
      switch (f.type) {
        case DeviceType.epson:
          out.add(('projector', 'Epson'));
        case DeviceType.nec:
          out.add(('projector', 'NEC'));
        case DeviceType.samsung:
          out.add(('tv', 'Samsung'));
        case DeviceType.lg:
          out.add(('tv', 'LG'));
        case DeviceType.androidTv:
          out.add(('tv', 'Xiaomi'));
        default:
          break;
      }
    }
    return out.toList();
  }

  Future<void> _openHint(String kind, String brand) async {
    final d = await Navigator.of(context).push<Device>(
      MaterialPageRoute(builder: (_) => IrTestScreen(kind: kind, brand: brand)),
    );
    if (d != null && mounted) Navigator.pop(context, d);
  }

  Future<void> _auto() async {
    final d = await Navigator.of(context).push<Device>(
      MaterialPageRoute(builder: (_) => IrUniversalScreen(kind: _kind)),
    );
    if (d != null && mounted) Navigator.pop(context, d);
  }

  @override
  Widget build(BuildContext context) {
    final popular = (_kind == 'tv' ? _popularTv : _popularPj).where(_brands.contains).toList();
    final q = _query.toLowerCase();
    final all = _brands.where((b) => q.isEmpty || b.toLowerCase().contains(q)).toList();
    return Scaffold(
      appBar: AppBar(title: Text('ИК-пульт', style: T.headline), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (_hasIr == false)
            const Box(
              color: Color(0xFF4A1B1B),
              child: Text('В этом телефоне нет ИК-передатчика'),
            )
          else
            const SizedBox(),
          const SizedBox(height: 14),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'tv', label: Text('📺 Телевизор')),
              ButtonSegment(value: 'projector', label: Text('📽️ Проектор')),
            ],
            selected: {_kind},
            onSelectionChanged: (s) {
              setState(() {
                _kind = s.first;
                _brands = const [];
              });
              _load();
            },
          ),
          ValueListenableBuilder<List<FoundDevice>>(
            valueListenable: NetScan.instance.found,
            builder: (context, found, _) {
              final hints = _hints(found);
              if (hints.isEmpty) return const SizedBox();
              return Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Box(
                  color: const Color(0xFF1E2A4A),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('✨ Нашёл в Wi-Fi — открой пульт этой марки:',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final h in hints)
                            ActionChip(
                              avatar: Text(h.$1 == 'tv' ? '📺' : '📽️'),
                              label: Text(h.$2, style: const TextStyle(fontWeight: FontWeight.w800)),
                              backgroundColor: Pal.card2,
                              onPressed: () => _openHint(h.$1, h.$2),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 96,
            child: BigTile(
              emoji: '🎯',
              title: 'Не знаю марку — автоподбор',
              subtitle: 'Телефон сам переберёт коды включения',
              colors: Pal.gIr,
              onTap: _auto,
            ),
          ),
          if (popular.isNotEmpty) ...[
            const SectionTitle('Популярные марки'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in popular)
                  ActionChip(
                    label: Text(b, style: const TextStyle(fontWeight: FontWeight.w700)),
                    backgroundColor: Pal.card2,
                    onPressed: () => _open(b),
                  ),
              ],
            ),
          ],
          const SectionTitle('Все марки'),
          TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Найти марку'),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 8),
          if (_brands.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
          for (final b in all)
            ListTile(
              title: Text(b.replaceAll('_', ' ')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(b),
            ),
          const SizedBox(height: 12),
          const SizedBox(),
        ],
      ),
    );
  }
}

/// Проверка вариантов пульта выбранной марки.
class IrTestScreen extends StatefulWidget {
  const IrTestScreen({super.key, required this.kind, required this.brand});
  final String kind;
  final String brand;

  @override
  State<IrTestScreen> createState() => _IrTestScreenState();
}

class _IrTestScreenState extends State<IrTestScreen> {
  List<IrRemote> _remotes = const [];

  @override
  void initState() {
    super.initState();
    IrDatabase.remotes(widget.kind, widget.brand).then((r) {
      if (mounted) setState(() => _remotes = r);
    });
  }

  Future<void> _test(IrRemote r, List<String> keys) async {
    for (final k in keys) {
      final b = r.byKey(k);
      if (b != null) {
        final ok = await IrBlaster.send(b.signal);
        if (!ok && mounted) snack(context, 'Не получилось отправить сигнал (нет ИК-передатчика?)');
        return;
      }
    }
    if (mounted) snack(context, 'У этого варианта нет такой кнопки.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.brand.replaceAll('_', ' '), style: T.headline), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Row(
            children: [
              Icon(Icons.settings_remote_rounded, color: Pal.muted, size: 18),
              SizedBox(width: 8),
              Text('Наведите телефон на технику', style: T.sub),
            ],
          ),
          if (_remotes.isEmpty)
            const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
          for (final r in _remotes)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Box(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Вариант ${r.index + 1}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    Text('${r.model.replaceAll('_', ' ')} • ${r.buttons.length} кнопок',
                        style: TextStyle(color: Pal.muted, fontSize: 12.5)),
                    const SizedBox(height: 10),
                    pair(
                      WideBtn(text: 'Громкость +', emoji: '🔊', onTap: () => _test(r, const ['volUp', 'up'])),
                      WideBtn(text: 'Вкл/Выкл', emoji: '⏻', onTap: () => _test(r, const ['power', 'powerOff', 'powerOn'])),
                    ),
                    pair(
                      WideBtn(text: 'Без звука', emoji: '🔇', onTap: () => _test(r, const ['mute', 'blank'])),
                      WideBtn(
                        text: 'Работает!',
                        emoji: '✅',
                        color: const Color(0xFF00A152),
                        onTap: () => Navigator.pop(context, _irDevice(r)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Автоподбор: перебирает коды «Вкл/Выкл» всех марок.
class IrUniversalScreen extends StatefulWidget {
  const IrUniversalScreen({super.key, required this.kind});
  final String kind;

  @override
  State<IrUniversalScreen> createState() => _IrUniversalScreenState();
}

class _IrUniversalScreenState extends State<IrUniversalScreen> {
  List<UniversalCode> _codes = const [];
  int _i = 0;
  bool _running = false;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    IrDatabase.universalPower(widget.kind).then((c) {
      if (mounted) setState(() => _codes = c);
    });
  }

  @override
  void dispose() {
    _run++;
    super.dispose();
  }

  Future<void> _start() async {
    if (_codes.isEmpty) return;
    final my = ++_run;
    setState(() => _running = true);
    while (mounted && my == _run && _i < _codes.length) {
      await IrBlaster.send(_codes[_i].signal);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted || my != _run) return;
      setState(() => _i++);
    }
    if (mounted && my == _run) setState(() => _running = false);
  }

  void _stop() {
    _run++;
    setState(() {
      _running = false;
      // человек нажал с опозданием — отступаем на шаг назад
      if (_i > 0) _i--;
    });
  }

  Future<void> _sendCurrent() async {
    if (_i < _codes.length) await IrBlaster.send(_codes[_i].signal);
  }

  Future<void> _save() async {
    if (_i >= _codes.length) return;
    final code = _codes[_i];
    final remotes = await IrDatabase.remotes(widget.kind, code.brand);
    if (!mounted) return;
    if (remotes.isEmpty) {
      snack(context, 'Для этой марки нет полного пульта 😕');
      return;
    }
    final name = code.model.toLowerCase();
    var idx = remotes.indexWhere((r) => name.contains(r.model.toLowerCase()));
    if (idx < 0) idx = 0;
    // Пульт марки целиком + точный код питания, который только что сработал.
    Navigator.pop(
      context,
      Device(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: code.brand.replaceAll('_', ' '),
        ip: '',
        type: DeviceType.ir,
        extra: {
          'irRemote': '${widget.kind}|${code.brand}|smart',
          'irKind': widget.kind,
          'brand': code.brand,
          'irPower': jsonEncode(code.signal),
          'irVariant': '$idx',
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _codes.length;
    final cur = _i < total ? _codes[_i] : null;
    return Scaffold(
      appBar: AppBar(title: Text('Автоподбор', style: T.headline), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Row(
            children: [
              Icon(Icons.settings_remote_rounded, color: Pal.muted, size: 18),
              SizedBox(width: 8),
              Expanded(child: Text('Наведите телефон. Выключилось — жмите «Сработало!»', style: T.sub)),
            ],
          ),
          const SizedBox(height: 16),
          Box(
            child: Column(
              children: [
                Text(total == 0 ? 'Загружаю коды…' : 'Код ${_i + 1 > total ? total : _i + 1} из $total',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(cur == null ? '—' : 'Марка: ${cur.brand.replaceAll('_', ' ')}', style: TextStyle(color: Pal.muted)),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(Pal.r(8)),
                  child: LinearProgressIndicator(value: total == 0 ? 0 : _i / total, minHeight: 8),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_running)
            WideBtn(text: 'Сработало!', emoji: '🙌', color: const Color(0xFF00A152), onTap: _stop)
          else
            WideBtn(text: _i == 0 ? 'Старт' : 'Продолжить перебор', emoji: '▶️', color: Pal.brand, onTap: _start),
          if (!_running && _i > 0 && cur != null) ...[
            const SectionTitle('Найден код? Проверь его'),
            pair(
              WideBtn(
                  text: 'Назад',
                  emoji: '◀️',
                  onTap: () => setState(() {
                        if (_i > 0) _i--;
                      })),
              WideBtn(
                  text: 'Вперёд',
                  emoji: '▶️',
                  onTap: () => setState(() {
                        if (_i < total - 1) _i++;
                      })),
            ),
            pair(
              WideBtn(text: 'Проверить', emoji: '📡', onTap: _sendCurrent),
              WideBtn(text: 'Это он!', emoji: '✅', color: const Color(0xFF00A152), onTap: _save),
            ),
          ],
        ],
      ),
    );
  }
}
