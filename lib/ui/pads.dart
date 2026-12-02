// Кнопки пульта: для телевизора и для проектора.
import 'package:flutter/material.dart';

import '../drivers/driver.dart';
import '../drivers/epson.dart';
import '../drivers/pjlink.dart';
import 'kit.dart';

typedef KeyPress = void Function(RKey k);

class _Has {
  _Has(this.keys);
  final Set<RKey> keys;
  bool call(RKey k) => keys.contains(k);
  bool any(List<RKey> list) => list.any(keys.contains);
}

Widget _dpad(_Has has, KeyPress press) {
  Widget arrow(RKey k, IconData i) =>
      has(k) ? KeyBtn(icon: i, onTap: () => press(k), size: 60) : const SizedBox(width: 60, height: 60);
  return Center(
    child: Container(
      width: 236,
      height: 236,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(colors: [Pal.card2, Pal.card]),
        border: Border.all(color: Pal.line, width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          arrow(RKey.up, Icons.keyboard_arrow_up_rounded),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              arrow(RKey.left, Icons.keyboard_arrow_left_rounded),
              const SizedBox(width: 6),
              has(RKey.ok)
                  ? KeyBtn(text: 'OK', onTap: () => press(RKey.ok), size: 76, color: Pal.accent)
                  : const SizedBox(width: 76, height: 76),
              const SizedBox(width: 6),
              arrow(RKey.right, Icons.keyboard_arrow_right_rounded),
            ],
          ),
          arrow(RKey.down, Icons.keyboard_arrow_down_rounded),
        ],
      ),
    ),
  );
}

Widget _rocker(String title, List<Widget> children) {
  return Column(
    children: [
      Text(title, style: const TextStyle(color: Pal.muted, fontSize: 12.5)),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(color: Pal.card, borderRadius: BorderRadius.circular(40)),
        child: Column(children: [
          for (final c in children) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: c),
        ]),
      ),
    ],
  );
}

class NumberPad extends StatelessWidget {
  const NumberPad({super.key, required this.press});
  final KeyPress press;

  @override
  Widget build(BuildContext context) {
    Widget n(int i) => KeyBtn(text: '$i', onTap: () => press(numberKeys[i]), size: 56);
    return Column(
      children: [
        for (final row in const [
          [1, 2, 3],
          [4, 5, 6],
          [7, 8, 9],
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (final i in row) n(i)]),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [n(0)]),
        ),
      ],
    );
  }
}

/// Пульт телевизора.
class TvPad extends StatelessWidget {
  const TvPad({super.key, required this.driver, required this.press});
  final RemoteDriver driver;
  final KeyPress press;

  @override
  Widget build(BuildContext context) {
    final has = _Has(driver.supported);
    final media = <(RKey, IconData)>[
      (RKey.prev, Icons.skip_previous_rounded),
      (RKey.rewind, Icons.fast_rewind_rounded),
      (RKey.play, Icons.play_arrow_rounded),
      (RKey.playPause, Icons.play_circle_outline),
      (RKey.pause, Icons.pause_rounded),
      (RKey.stop, Icons.stop_rounded),
      (RKey.forward, Icons.fast_forward_rounded),
      (RKey.next, Icons.skip_next_rounded),
    ].where((e) => has(e.$1)).toList();
    final colors = <(RKey, Color)>[
      (RKey.red, const Color(0xFFE53935)),
      (RKey.green, const Color(0xFF43A047)),
      (RKey.yellow, const Color(0xFFFDD835)),
      (RKey.blue, const Color(0xFF1E88E5)),
    ].where((e) => has(e.$1)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (has(RKey.power))
              KeyBtn(icon: Icons.power_settings_new_rounded, onTap: () => press(RKey.power), color: Pal.red, label: 'Вкл/Выкл')
            else
              const SizedBox(width: 62),
            Row(children: [
              if (has(RKey.input)) KeyBtn(icon: Icons.input_rounded, onTap: () => press(RKey.input), label: 'Вход'),
              const SizedBox(width: 12),
              if (has(RKey.settings))
                KeyBtn(icon: Icons.tune_rounded, onTap: () => press(RKey.settings), label: 'Настройки'),
              if (!has(RKey.settings) && has(RKey.info))
                KeyBtn(icon: Icons.info_outline_rounded, onTap: () => press(RKey.info), label: 'Инфо'),
            ]),
          ],
        ),
        const SizedBox(height: 18),
        if (has.any(const [RKey.up, RKey.down, RKey.left, RKey.right, RKey.ok])) _dpad(has, press),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            if (has(RKey.back)) KeyBtn(icon: Icons.arrow_back_rounded, onTap: () => press(RKey.back), label: 'Назад'),
            if (has(RKey.home)) KeyBtn(icon: Icons.home_rounded, onTap: () => press(RKey.home), label: 'Домой'),
            if (has(RKey.menu)) KeyBtn(icon: Icons.menu_rounded, onTap: () => press(RKey.menu), label: 'Меню'),
            if (has(RKey.guide)) KeyBtn(icon: Icons.view_list_rounded, onTap: () => press(RKey.guide), label: 'Гид'),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (has(RKey.volUp) || has(RKey.volDown))
              _rocker('Громкость', [
                KeyBtn(icon: Icons.add_rounded, onTap: () => press(RKey.volUp)),
                if (has(RKey.mute))
                  KeyBtn(icon: Icons.volume_off_rounded, onTap: () => press(RKey.mute), size: 50, color: Pal.card2),
                KeyBtn(icon: Icons.remove_rounded, onTap: () => press(RKey.volDown)),
              ]),
            if (has(RKey.chUp) || has(RKey.chDown))
              _rocker('Каналы', [
                KeyBtn(icon: Icons.keyboard_arrow_up_rounded, onTap: () => press(RKey.chUp)),
                const SizedBox(height: 50),
                KeyBtn(icon: Icons.keyboard_arrow_down_rounded, onTap: () => press(RKey.chDown)),
              ]),
          ],
        ),
        if (media.isNotEmpty) ...[
          const SizedBox(height: 18),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [for (final m in media) KeyBtn(icon: m.$2, onTap: () => press(m.$1), size: 52)],
          ),
        ],
        if (colors.isNotEmpty) ...[
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final c in colors)
                Material(
                  color: c.$2,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    onTap: () {
                      tap();
                      press(c.$1);
                    },
                    child: const SizedBox(width: 60, height: 22),
                  ),
                ),
            ],
          ),
        ],
        if (has(RKey.youtube) || has(RKey.netflix)) ...[
          const SizedBox(height: 14),
          pair(
            has(RKey.youtube)
                ? WideBtn(text: 'YouTube', emoji: '▶️', onTap: () => press(RKey.youtube), color: const Color(0xFFC4302B))
                : const SizedBox(),
            has(RKey.netflix)
                ? WideBtn(text: 'Netflix', emoji: '🎬', onTap: () => press(RKey.netflix), color: const Color(0xFF8E0E0E))
                : const SizedBox(),
          ),
        ],
        if (has(RKey.num1)) ...[
          const SizedBox(height: 8),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              title: const Text('🔢 Цифры', style: TextStyle(fontWeight: FontWeight.w700)),
              children: [NumberPad(press: press)],
            ),
          ),
        ],
      ],
    );
  }
}

/// Пульт проектора: показывает только то, что умеет этот проектор.
class ProjectorPad extends StatelessWidget {
  const ProjectorPad({super.key, required this.driver, required this.press});
  final RemoteDriver driver;
  final KeyPress press;

  @override
  Widget build(BuildContext context) {
    final has = _Has(driver.supported);
    final d = driver;
    final pj = d is PjLinkDriver ? d : (d is EpsonDriver ? d.pjlink : null);
    final info = pj?.info;

    Widget btn(String t, String e, RKey k, {Color? color}) =>
        has(k) ? WideBtn(text: t, emoji: e, onTap: () => press(k), color: color) : const SizedBox();

    final inputs = <Widget>[
      if (info != null && info.inputs.isNotEmpty) ...[
        for (final i in info.inputs) WideBtn(text: i.name, emoji: '🔌', onTap: () => pj!.selectInput(i)),
      ] else ...[
        if (has(RKey.hdmi1)) btn('HDMI 1', '🔌', RKey.hdmi1),
        if (has(RKey.hdmi2)) btn('HDMI 2', '🔌', RKey.hdmi2),
        if (has(RKey.pc)) btn('Компьютер', '💻', RKey.pc),
        if (has(RKey.video)) btn('Видео', '📼', RKey.video),
        if (has(RKey.usb)) btn('USB', '💾', RKey.usb),
        if (has(RKey.lan)) btn('Сеть', '🌐', RKey.lan),
      ],
      if (has(RKey.input)) btn('Сменить вход', '🔁', RKey.input),
      if (has(RKey.nextSource)) btn('Следующий вход', '🎰', RKey.nextSource),
      if (has(RKey.sourceRestore)) btn('Вернуть вход', '↩️', RKey.sourceRestore),
    ];

    final picture = <Widget>[
      if (has(RKey.freeze)) btn('Стоп-кадр', '❄️', RKey.freeze, color: const Color(0xFF0277BD)),
      if (has(RKey.blank)) btn('Скрыть экран', '⬛', RKey.blank, color: const Color(0xFF37474F)),
      if (!has(RKey.freeze) && has(RKey.freezeOn)) btn('Стоп-кадр', '❄️', RKey.freezeOn, color: const Color(0xFF0277BD)),
      if (!has(RKey.freeze) && has(RKey.freezeOff)) btn('Продолжить', '▶️', RKey.freezeOff),
      if (!has(RKey.blank) && has(RKey.picMuteOn)) btn('Скрыть экран', '⬛', RKey.picMuteOn, color: const Color(0xFF37474F)),
      if (has(RKey.picMuteOff)) btn('Показать картинку', '🖼️', RKey.picMuteOff),
      if (has(RKey.aspect)) btn('Формат', '📐', RKey.aspect),
      if (has(RKey.autoAdjust)) btn('Авто', '✨', RKey.autoAdjust),
      if (has(RKey.colorMode)) btn('Режим цвета', '🎨', RKey.colorMode),
      if (has(RKey.flipOn)) btn('Вверх ногами', '🙃', RKey.flipOn),
      if (has(RKey.flipOff)) btn('Вернуть', '🙂', RKey.flipOff),
      if (has(RKey.mirror)) btn('Зеркало', '🪞', RKey.mirror),
      if (has(RKey.ceiling)) btn('Перевернуть ↕', '↕️', RKey.ceiling),
      if (has(RKey.blackScreen)) btn('Чёрный экран', '⬛', RKey.blackScreen, color: const Color(0xFF212121)),
      if (has(RKey.blueScreen)) btn('Синий экран', '🔵', RKey.blueScreen, color: const Color(0xFF1565C0)),
      if (has(RKey.logoScreen)) btn('Заставка', '🖼️', RKey.logoScreen),
      if (has(RKey.ecoToggle)) btn('Яркость эко/норм', '🌗', RKey.ecoToggle),
    ];

    final zoom = <Widget>[
      if (has(RKey.zoomIn)) btn('Зум +', '🔍', RKey.zoomIn),
      if (has(RKey.zoomOut)) btn('Зум −', '🔎', RKey.zoomOut),
      if (has(RKey.focusIn)) btn('Фокус +', '🎯', RKey.focusIn),
      if (has(RKey.focusOut)) btn('Фокус −', '🎯', RKey.focusOut),
      if (has(RKey.keystoneUp)) btn('Трапеция +', '⏶', RKey.keystoneUp),
      if (has(RKey.keystoneDown)) btn('Трапеция −', '⏷', RKey.keystoneDown),
    ];

    final sound = <Widget>[
      if (has(RKey.volDown)) btn('Тише', '🔉', RKey.volDown),
      if (has(RKey.volUp)) btn('Громче', '🔊', RKey.volUp),
      if (has(RKey.mute)) btn('Без звука', '🔇', RKey.mute),
      if (!has(RKey.mute) && has(RKey.soundMuteOn)) btn('Без звука', '🔇', RKey.soundMuteOn),
      if (!has(RKey.mute) && has(RKey.soundMuteOff)) btn('Со звуком', '🔈', RKey.soundMuteOff),
    ];

    List<Widget> grid(List<Widget> items) => [
          for (var i = 0; i < items.length; i += 2)
            pair(items[i], i + 1 < items.length ? items[i + 1] : const SizedBox()),
        ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (info != null)
          Box(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('📽️ ${info.title}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                if (info.lampHours != null) Text('💡 Лампа проработала: ${info.lampHours} ч'),
                if (info.filterHours != null) Text('🌀 Фильтр: ${info.filterHours} ч'),
                for (final p in info.problems) Text('⚠️ $p', style: const TextStyle(color: Pal.red)),
              ],
            ),
          ),
        const SectionTitle('Питание'),
        if (has(RKey.powerOn) && has(RKey.powerOff))
          pair(btn('Включить', '⚡', RKey.powerOn, color: const Color(0xFF00A152)),
              btn('Выключить', '⏻', RKey.powerOff, color: Pal.red))
        else if (has(RKey.power))
          btn('Вкл / Выкл', '⏻', RKey.power, color: Pal.red),
        if (picture.isNotEmpty) ...[const SectionTitle('Картинка'), ...grid(picture)],
        if (zoom.isNotEmpty) ...[const SectionTitle('Зум, фокус, трапеция'), ...grid(zoom)],
        if (sound.isNotEmpty) ...[const SectionTitle('Звук'), ...grid(sound)],
        if (inputs.isNotEmpty) ...[const SectionTitle('Откуда картинка (вход)'), ...grid(inputs)],
        if (has.any(const [RKey.up, RKey.down, RKey.menu])) ...[
          const SectionTitle('Меню проектора'),
          _dpad(has, press),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              if (has(RKey.back)) KeyBtn(icon: Icons.arrow_back_rounded, onTap: () => press(RKey.back), label: 'Назад'),
              if (has(RKey.menu)) KeyBtn(icon: Icons.menu_rounded, onTap: () => press(RKey.menu), label: 'Меню'),
              if (has(RKey.home)) KeyBtn(icon: Icons.home_rounded, onTap: () => press(RKey.home), label: 'Домой'),
            ],
          ),
        ],
        if (pj != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TextButton.icon(
              onPressed: () => pj.connect(),
              icon: const Icon(Icons.refresh),
              label: const Text('Обновить информацию о проекторе'),
            ),
          ),
      ],
    );
  }
}

/// Все кнопки оригинального ИК-пульта.
class AllButtons extends StatelessWidget {
  const AllButtons({super.key, required this.driver});
  final RemoteDriver driver;

  @override
  Widget build(BuildContext context) {
    final names = driver.namedButtons;
    if (names.isEmpty) return const SizedBox();
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        title: Text('🎛️ Все кнопки пульта (${names.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final n in names)
                ActionChip(
                  label: Text(n.replaceAll('_', ' ')),
                  backgroundColor: Pal.card2,
                  onPressed: () {
                    tap();
                    driver.pressNamed(n);
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
