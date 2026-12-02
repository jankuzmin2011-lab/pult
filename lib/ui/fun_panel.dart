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
          height: 78,
          child: BigTile(
            emoji: '🖼️',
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
                color: Pal.accent,
                child: Row(
                  children: [
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2)),
                    const SizedBox(width: 12),
                    Expanded(child: Text('Работает: $running', style: T.headline)),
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
          Group(children: [
            for (final a in extras) Cell(emoji: a.emoji, title: a.title, onTap: () => _extra(context, a)),
          ]),
        ],
        if (tricks.isNotEmpty) ...[
          const SectionTitle('Приколы с пультом'),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.2,
            children: [
              for (final t in tricks)
                Box(
                  padding: const EdgeInsets.all(14),
                  onTap: () => runner.start(t),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.emoji, style: const TextStyle(fontSize: 26)),
                      const SizedBox(height: 6),
                      Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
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
          const SectionTitle('Таймер сна'),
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
                    Pressable(
                      onTap: () => runner.setSleep(m),
                      scale: 0.92,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(color: Pal.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Pal.line)),
                        child: Text('$m мин', style: const TextStyle(fontWeight: FontWeight.w500)),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
        const SizedBox(height: 14),
        const Text(
          'Шутите по-доброму. Прикол «Призрак» работает, пока открыт этот экран.',
          style: T.caption,
        ),
      ],
    );
  }
}
