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
        subtitle: sub,
        chevron: false,
      );

  Widget _step(int n, String title, String text) => Cell(
        leading: IconBadge(
          color: Pal.accent,
          child: Text('$n', style: const TextStyle(color: Pal.accentLight, fontWeight: FontWeight.w700, fontSize: 16)),
        ),
        title: title,
        subtitle: text,
        chevron: false,
      );

  @override
  Widget build(BuildContext context) {
    final p = _ports;
    return Scaffold(
      appBar: AppBar(title: const Text('Проектор Epson', style: T.headline), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          Glass(
            child: Row(
              children: [
                const IconBadge(
                  color: Pal.accent,
                  size: 52,
                  child: SizedBox(width: 28, height: 28, child: CustomPaint(painter: ProjectorGlyph(Pal.accentLight))),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('Подключим за минуту', style: T.headline),
                      SizedBox(height: 3),
                      Text('Пульт сам пробует все способы Epson: ESC/VP.net, PJLink и веб-управление. '
                          'Пароли по умолчанию тоже пробует сам.',
                          style: T.sub),
                    ],
                  ),
                ),
              ],
            ),
          ),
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
                              : 'Проектор не нашёлся сам. Введите его IP-адрес ниже — я проверю, что мешает.',
                          style: T.sub,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SectionTitle('Проверить по IP-адресу'),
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
              _row('Управление ESC/VP.net', p.esc ? 'Порт 3629 открыт — больше всего функций' : 'Порт 3629 закрыт', p.esc),
              _row('PJLink', p.pj ? 'Порт 4352 открыт' : 'Порт 4352 закрыт', p.pj),
              _row('Веб-управление', p.web ? 'Порт 80 открыт' : 'Порт 80 закрыт', p.web),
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
          const SectionTitle('Что включить в проекторе'),
          Group(children: [
            _step(1, 'Сеть', 'Меню → «Сеть»: включите Wi-Fi или кабель LAN. Для Wi-Fi выберите режим «Расширенный», не «Быстрый».'),
            _step(2, 'Управление по сети',
                '«Сеть» → «Настройки сети» → «Другое» (или «Управление проектором»): «Связь команд» → «Совместимо», «PJLink» → «Вкл.».'),
            _step(3, 'Включение с телефона',
                '«Расширенные» → «Режим ожидания» → «Связь вкл.». Иначе выключенный проектор не слышит телефон.'),
            _step(4, 'Где IP-адрес', '«Сеть» → «Сетевые настройки» или источник «LAN» на пульте — там написан адрес.'),
            _step(5, 'Пароль', 'Если задан «Пароль монитора» или пароль PJLink, Пульт его спросит. Пустой и «admin» он пробует сам.'),
          ]),
          const SectionTitle('Нет сети у проектора?'),
          Group(children: [
            Cell(
              icon: Icons.settings_remote_rounded,
              color: Pal.red,
              title: 'ИК-пульт',
              subtitle: 'У Xiaomi есть ИК-передатчик: телефон работает как родной пульт Epson',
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
