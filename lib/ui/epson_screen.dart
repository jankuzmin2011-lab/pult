// Подключение проектора Epson: поиск, проверка по IP и подсказки, что включить в меню.
import 'package:flutter/material.dart';

import '../drivers/epson_web.dart';
import '../models.dart';
import '../util/scanner.dart';
import 'ir_setup_screen.dart';
import 'kit.dart';

class EpsonSetupScreen extends StatefulWidget {
  const EpsonSetupScreen({super.key});

  @override
  State<EpsonSetupScreen> createState() => _EpsonSetupScreenState();
}

class _EpsonSetupScreenState extends State<EpsonSetupScreen> {
  final NetScan _net = NetScan.instance;
  final TextEditingController _ip = TextEditingController();
  bool _checking = false;
  ({bool esc, bool pj, bool web})? _ports;
  String? _advice;
  String _checkedIp = '';

  @override
  void initState() {
    super.initState();
    _net.scan();
  }

  @override
  void dispose() {
    _ip.dispose();
    super.dispose();
  }

  void _done(String ip, String name) {
    Navigator.pop(
      context,
      Device(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name, ip: ip, type: DeviceType.epson),
    );
  }

  Future<void> _check() async {
    final ip = _ip.text.trim();
    if (!RegExp(r'^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$').hasMatch(ip)) {
      snack(context, 'Адрес должен быть таким: 192.168.1.20');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _checking = true;
      _ports = null;
      _advice = null;
    });
    final p = await EpsonDoctor.ports(ip);
    final a = await EpsonDoctor.explain(ip);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _ports = p;
      _advice = a;
      _checkedIp = ip;
    });
    if (p.esc || p.pj) {
      Haptics.success();
    } else {
      Haptics.error();
    }
  }

  Widget _row(String title, String sub, bool ok) => Cell(
        icon: ok ? Icons.check_rounded : Icons.close_rounded,
        color: ok ? Pal.green : Pal.red,
        title: title,
        subtitle: sub.isEmpty ? null : sub,
        chevron: false,
      );

  Widget _step(int n, String title, String text) => Cell(
        leading: IconBadge(
          color: Pal.accent,
          child: Text('$n', style: const TextStyle(color: Pal.accentLight, fontWeight: FontWeight.w700, fontSize: 16)),
        ),
        title: title,
        chevron: false,
        trailing: Pill(text, color: Pal.green),
      );

  void _showSteps() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Pal.sheet,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('В меню проектора', style: T.title),
              const SizedBox(height: 12),
              Group(children: [
                _step(1, 'Сеть → LAN / Wi-Fi', 'Вкл.'),
                _step(2, 'Сеть → Другое → Связь команд', 'Совместимо'),
                _step(3, 'Сеть → Другое → PJLink', 'Вкл.'),
                _step(4, 'Расширенные → Режим ожидания', 'Связь вкл.'),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _ports;
    return Scaffold(
      appBar: AppBar(title: const Text('Проектор Epson', style: T.headline), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          ValueListenableBuilder<List<FoundDevice>>(
            valueListenable: _net.found,
            builder: (context, found, _) {
              final pj = found.where((f) => f.type.isWifiProjector).toList();
              return ValueListenableBuilder<double?>(
                valueListenable: _net.progress,
                builder: (context, prog, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionTitle(prog != null ? 'Ищу проекторы… ${(prog * 100).round()}%' : 'Проекторы в сети',
                        action: prog == null ? 'Искать' : null, onAction: () => _net.scan(force: true)),
                    if (pj.isNotEmpty)
                      Group(children: [
                        for (final f in pj)
                          Cell(
                            leading: const IconBadge(
                              color: Pal.accent,
                              child: SizedBox(width: 22, height: 22, child: CustomPaint(painter: ProjectorGlyph(Pal.accentLight))),
                            ),
                            title: f.name,
                            subtitle: '${f.type.title} · ${f.ip}',
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                              decoration: BoxDecoration(color: Pal.accent, borderRadius: BorderRadius.circular(20)),
                              child: const Text('Подключить',
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Colors.white)),
                            ),
                            onTap: () => _done(f.ip, f.name),
                          ),
                      ])
                    else
                      Glass(
                        child: Text(
                          prog != null
                              ? 'Ищу…'
                              : 'Не найден — введите IP ниже',
                          style: T.sub,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SectionTitle('По IP-адресу'),
          TextField(
            controller: _ip,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: fieldDecoration('Например 192.168.1.20'),
            onSubmitted: (_) => _check(),
          ),
          const SizedBox(height: 10),
          WideBtn(
            text: _checking ? 'Проверяю…' : 'Проверить',
            icon: Icons.network_check_rounded,
            color: Pal.accent,
            onTap: _checking ? () {} : _check,
          ),
          if (p != null) ...[
            const SizedBox(height: 12),
            Group(children: [
              _row('Управление Epson', '', p.esc),
              _row('PJLink', '', p.pj),
              _row('Веб', '', p.web),
            ]),
            if (_advice != null) ...[
              const SizedBox(height: 10),
              Glass(tint: Pal.orange, child: Text(_advice!, style: const TextStyle(color: Pal.text, height: 1.45))),
            ],
            const SizedBox(height: 10),
            WideBtn(
              text: p.esc || p.pj || p.web ? 'Подключить' : 'Всё равно добавить',
              icon: Icons.link_rounded,
              color: p.esc || p.pj || p.web ? Pal.green : null,
              onTap: () => _done(_checkedIp, 'Проектор Epson (.${_checkedIp.split('.').last})'),
            ),
          ],
          const SizedBox(height: 18),
          WideBtn(text: 'Что включить в проекторе', icon: Icons.checklist_rounded, onTap: _showSteps),
          const SectionTitle('Без сети'),
          Group(children: [
            Cell(
              icon: Icons.settings_remote_rounded,
              color: Pal.red,
              title: 'ИК-пульт',
              onTap: () async {
                final d = await Navigator.of(context).push<Device>(MaterialPageRoute(builder: (_) => const IrSetupScreen()));
                if (d != null && context.mounted) Navigator.pop(context, d);
              },
            ),
          ]),
        ],
      ),
    );
  }
}
