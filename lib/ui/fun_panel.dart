// Вкладка «Приколы» на экране пульта.
import 'package:flutter/material.dart';

import '../drivers/driver.dart';
import '../fun/fun.dart';
import '../screen/show_screen.dart';
import 'kit.dart';

class FunPanel extends StatelessWidget {
  const FunPanel({super.key, required this.driver, required this.runner});
  final RemoteDriver driver;
  final FunRunner runner;

  Future<void> _extra(BuildContext context, ExtraAction a) async {
    var text = '';
    final hint = a.askText;
    if (hint != null) {
      final t = await askText(context, a.title, hint);
      if (t == null) return;
      text = t;
    }
    try {
      await a.run(text);
    } catch (e) {
      if (context.mounted) snack(context, netError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tricks = funTricks.where((t) => t.available(runner)).toList();
    final extras = driver.extras;
    final ip = driver.device.ip;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        SizedBox(
          height: 120,
          child: BigTile(
            emoji: '🖼️🔊',
            title: 'Картинки и звуки на экран',
            subtitle: 'Фото, надписи, «Нет сигнала», «разбитый экран», сирена и другое',
            colors: Pal.gFun,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ShowScreen(preferIp: ip.isEmpty ? null : ip)),
            ),
          ),
        ),
        ValueListenableBuilder<String?>(
          valueListenable: runner.running,
          builder: (context, running, _) {
            if (running == null) return const SizedBox(height: 4);
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Box(
                color: const Color(0xFF3A1D5C),
                child: Row(
                  children: [
                    const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
                    const SizedBox(width: 12),
                    Expanded(child: Text('Работает: $running', style: const TextStyle(fontWeight: FontWeight.w700))),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Pal.red),
                      onPressed: runner.stop,
                      child: const Text('Стоп'),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        if (extras.isNotEmpty) ...[
          const SectionTitle('Особые функции этого устройства'),
          for (final a in extras)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: WideBtn(text: a.title, emoji: a.emoji, onTap: () => _extra(context, a)),
            ),
        ],
        if (tricks.isNotEmpty) ...[
          const SectionTitle('Приколы с пультом'),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.25,
            children: [
              for (final t in tricks)
                Box(
                  padding: const EdgeInsets.all(12),
                  onTap: () => runner.start(t),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.emoji, style: const TextStyle(fontSize: 28)),
                      const SizedBox(height: 4),
                      Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      const SizedBox(height: 2),
                      Expanded(
                        child: Text(t.about,
                            overflow: TextOverflow.fade,
                            style: const TextStyle(fontSize: 11.5, color: Pal.muted)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
        if (driver.supported.contains(RKey.power) || driver.supported.contains(RKey.powerOff)) ...[
          const SectionTitle('😴 Таймер сна'),
          ValueListenableBuilder<DateTime?>(
            valueListenable: runner.sleepAt,
            builder: (context, at, _) {
              if (at != null) {
                final t = TimeOfDay.fromDateTime(at);
                return Box(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('Выключится в ${t.format(context)} (держи приложение открытым)',
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      TextButton(onPressed: runner.cancelSleep, child: const Text('Отменить')),
                    ],
                  ),
                );
              }
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in const [1, 5, 15, 30, 60, 90])
                    ActionChip(
                      label: Text('$m мин'),
                      backgroundColor: Pal.card2,
                      onPressed: () {
                        tap();
                        runner.setSleep(m);
                      },
                    ),
                ],
              );
            },
          ),
        ],
        const SizedBox(height: 14),
        const Text(
          'Шути по-доброму 🙂 Прикол «Призрак» работает, пока открыт этот экран.',
          style: TextStyle(color: Pal.muted, fontSize: 12.5),
        ),
      ],
    );
  }
}
