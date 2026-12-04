// Кнопки пульта: для телевизора и для проектора. Кнопки — жидкое стекло.
import 'package:flutter/material.dart';

import '../drivers/driver.dart';
import '../drivers/epson.dart';
import '../drivers/ir_driver.dart';
import '../drivers/pjlink.dart';
import 'kit.dart';

typedef KeyPress = void Function(RKey k);

class _Has {
  _Has(this.keys);
  final Set<RKey> keys;
  bool call(RKey k) => keys.contains(k);
  bool any(List<RKey> list) => list.any(keys.contains);
}

/// Стеклянный диск со стрелками и кнопкой OK (как у Apple TV).
Widget _dpad(_Has has, KeyPress press) {
  Widget arrow(RKey k, IconData i) => has(k)
      ? Pressable(
          onTap: () => press(k),
          scale: 0.8,
          child: SizedBox(width: 64, height: 64, child: Icon(i, color: Pal.text, size: 34)),
        )
      : const SizedBox(width: 64, height: 64);
  return Center(
    child: GlassLayer(
      child: GlassShape(
        oval: true,
        width: 248,
        height: 248,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            arrow(RKey.up, Icons.keyboard_arrow_up_rounded),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                arrow(RKey.left, Icons.keyboard_arrow_left_rounded),
                has(RKey.ok)
                    ? Pressable(
                        onTap: () => press(RKey.ok),
                        scale: 0.9,
                        child: Container(
                          width: 92,
                          height: 92,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Pal.fill,
                            border: Border.all(color: Pal.line, width: 0.8),
                          ),
                          child: Text('OK',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Pal.text, letterSpacing: -0.3)),
                        ),
                      )
                    : const SizedBox(width: 92, height: 92),
                arrow(RKey.right, Icons.keyboard_arrow_right_rounded),
              ],
            ),
            arrow(RKey.down, Icons.keyboard_arrow_down_rounded),
          ],
        ),
      ),
    ),
  );
}

/// Вертикальная стеклянная «качелька»: громкость или каналы.
Widget _rocker(String title, {required VoidCallback up, required VoidCallback down, IconData upIcon = Icons.add_rounded, IconData downIcon = Icons.remove_rounded, Widget? middle}) {
  Widget b(IconData i, VoidCallback f) => Pressable(
        onTap: f,
        scale: 0.8,
        child: SizedBox(width: 70, height: 62, child: Icon(i, color: Pal.text, size: 28)),
      );
  return Column(
    children: [
      GlassShape(
        radius: 35,
        width: 70,
        height: 196,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [b(upIcon, up), middle ?? const SizedBox(), b(downIcon, down)],
        ),
      ),
      const SizedBox(height: 8),
      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Pal.muted, fontSize: 12.5, fontWeight: FontWeight.w500)),
    ],
  );
}

class NumberPad extends StatelessWidget {
  const NumberPad({super.key, required this.press});
  final KeyPress press;

  @override
  Widget build(BuildContext context) {
    Widget n(int i) => KeyBtn(text: '$i', onTap: () => press(numberKeys[i]), size: 60);
    return GlassLayer(
      child: Column(
        children: [
          for (final row in const [
            [1, 2, 3],
            [4, 5, 6],
            [7, 8, 9],
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (final i in row) n(i)]),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [n(0)]),
          ),
        ],
      ),
    );
  }
}

Widget _expander(BuildContext context, String title, List<Widget> children, {bool open = false}) {
  return Theme(
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: ExpansionTile(
      initiallyExpanded: open,
      tilePadding: const EdgeInsets.symmetric(horizontal: 4),
      title: Text(title, style: T.headline),
      iconColor: Pal.muted,
      collapsedIconColor: Pal.muted,
      children: children,
    ),
  );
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
      (RKey.red, const Color(0xFFFF453A)),
      (RKey.green, const Color(0xFF30D158)),
      (RKey.yellow, const Color(0xFFFFD60A)),
      (RKey.blue, const Color(0xFF0A84FF)),
    ].where((e) => has(e.$1)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassLayer(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (has(RKey.power))
                KeyBtn(icon: Icons.power_settings_new_rounded, onTap: () => press(RKey.power), color: Pal.red, label: 'Питание')
              else
                const SizedBox(width: 62),
              Row(children: [
                if (has(RKey.input)) KeyBtn(icon: Icons.input_rounded, onTap: () => press(RKey.input), label: 'Вход'),
                const SizedBox(width: 14),
                if (has(RKey.settings))
                  KeyBtn(icon: Icons.tune_rounded, onTap: () => press(RKey.settings), label: 'Настройки'),
                if (!has(RKey.settings) && has(RKey.info))
                  KeyBtn(icon: Icons.info_outline_rounded, onTap: () => press(RKey.info), label: 'Инфо'),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (has.any(const [RKey.up, RKey.down, RKey.left, RKey.right, RKey.ok])) _dpad(has, press),
        const SizedBox(height: 22),
        GlassLayer(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              if (has(RKey.back)) KeyBtn(icon: Icons.arrow_back_rounded, onTap: () => press(RKey.back), label: 'Назад'),
              if (has(RKey.home)) KeyBtn(icon: Icons.home_rounded, onTap: () => press(RKey.home), label: 'Домой'),
              if (has(RKey.menu)) KeyBtn(icon: Icons.menu_rounded, onTap: () => press(RKey.menu), label: 'Меню'),
              if (has(RKey.guide)) KeyBtn(icon: Icons.view_list_rounded, onTap: () => press(RKey.guide), label: 'Гид'),
            ],
          ),
        ),
        const SizedBox(height: 22),
        GlassLayer(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (has(RKey.volUp) || has(RKey.volDown))
                _rocker('Громкость', up: () => press(RKey.volUp), down: () => press(RKey.volDown)),
              if (has(RKey.mute))
                Padding(
                  padding: const EdgeInsets.only(top: 66),
                  child: KeyBtn(icon: Icons.volume_off_rounded, onTap: () => press(RKey.mute), size: 58, label: 'Без звука'),
                ),
              if (has(RKey.chUp) || has(RKey.chDown))
                _rocker('Каналы',
                    up: () => press(RKey.chUp),
                    down: () => press(RKey.chDown),
                    upIcon: Icons.keyboard_arrow_up_rounded,
                    downIcon: Icons.keyboard_arrow_down_rounded),
            ],
          ),
        ),
        if (media.isNotEmpty) ...[
          const SizedBox(height: 22),
          GlassLayer(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [for (final m in media) KeyBtn(icon: m.$2, onTap: () => press(m.$1), size: 54)],
            ),
          ),
        ],
        if (colors.isNotEmpty) ...[
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final c in colors)
                Pressable(
                  onTap: () => press(c.$1),
                  scale: 0.9,
                  child: Container(
                    width: 64,
                    height: 26,
                    decoration: BoxDecoration(color: c.$2, borderRadius: BorderRadius.circular(Pal.r(13))),
                  ),
                ),
            ],
          ),
        ],
        if (has(RKey.youtube) || has(RKey.netflix)) ...[
          const SizedBox(height: 18),
          pair(
            has(RKey.youtube)
                ? WideBtn(text: 'YouTube', icon: Icons.smart_display_rounded, onTap: () => press(RKey.youtube), color: const Color(0xFFD62C26))
                : const SizedBox(),
            has(RKey.netflix)
                ? WideBtn(text: 'Netflix', icon: Icons.movie_rounded, onTap: () => press(RKey.netflix), color: const Color(0xFF8E0E0E))
                : const SizedBox(),
          ),
        ],
        if (has(RKey.num1)) ...[
          const SizedBox(height: 8),
          _expander(context, 'Цифры', [NumberPad(press: press)]),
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

    Widget t(String label, IconData icon, RKey k, {Color? color}) =>
        ControlTile(label: label, icon: icon, color: color, onTap: () => press(k));

    final inputs = <Widget>[
      if (info != null && info.inputs.isNotEmpty) ...[
        for (final i in info.inputs) ControlTile(label: i.name, icon: Icons.input_rounded, onTap: () => pj!.selectInput(i)),
      ] else ...[
        if (has(RKey.hdmi1)) t('HDMI 1', Icons.settings_input_hdmi_rounded, RKey.hdmi1),
        if (has(RKey.hdmi2)) t('HDMI 2', Icons.settings_input_hdmi_rounded, RKey.hdmi2),
        if (has(RKey.pc)) t('Компьютер', Icons.laptop_rounded, RKey.pc),
        if (has(RKey.video)) t('Видео', Icons.videocam_rounded, RKey.video),
        if (has(RKey.usb)) t('USB', Icons.usb_rounded, RKey.usb),
        if (has(RKey.lan)) t('Сеть', Icons.lan_rounded, RKey.lan),
      ],
      if (has(RKey.input)) t('Сменить вход', Icons.swap_horiz_rounded, RKey.input),
      if (has(RKey.nextSource)) t('Следующий вход', Icons.shuffle_rounded, RKey.nextSource),
      if (has(RKey.sourceRestore)) t('Вернуть вход', Icons.undo_rounded, RKey.sourceRestore),
    ];

    final picture = <Widget>[
      if (has(RKey.freeze)) t('Стоп-кадр', Icons.ac_unit_rounded, RKey.freeze, color: Pal.cyan),
      if (has(RKey.blank)) t('Скрыть экран', Icons.visibility_off_rounded, RKey.blank),
      if (!has(RKey.freeze) && has(RKey.freezeOn)) t('Стоп-кадр', Icons.ac_unit_rounded, RKey.freezeOn, color: Pal.cyan),
      if (!has(RKey.freeze) && has(RKey.freezeOff)) t('Продолжить', Icons.play_arrow_rounded, RKey.freezeOff),
      if (!has(RKey.blank) && has(RKey.picMuteOn)) t('Скрыть экран', Icons.visibility_off_rounded, RKey.picMuteOn),
      if (has(RKey.picMuteOff)) t('Показать', Icons.visibility_rounded, RKey.picMuteOff),
      if (has(RKey.aspect)) t('Формат', Icons.aspect_ratio_rounded, RKey.aspect),
      if (has(RKey.autoAdjust)) t('Авто', Icons.auto_fix_high_rounded, RKey.autoAdjust),
      if (has(RKey.colorMode)) t('Режим цвета', Icons.palette_rounded, RKey.colorMode),
      if (has(RKey.flipOn)) t('Вверх ногами', Icons.screen_rotation_rounded, RKey.flipOn),
      if (has(RKey.flipOff)) t('Вернуть', Icons.restart_alt_rounded, RKey.flipOff),
      if (has(RKey.mirror)) t('Зеркало', Icons.flip_rounded, RKey.mirror),
      if (has(RKey.ceiling)) t('Перевернуть', Icons.swap_vert_rounded, RKey.ceiling),
      if (has(RKey.blackScreen)) t('Чёрный экран', Icons.square_rounded, RKey.blackScreen),
      if (has(RKey.blueScreen)) t('Синий экран', Icons.crop_square_rounded, RKey.blueScreen, color: Pal.accent),
      if (has(RKey.logoScreen)) t('Заставка', Icons.image_rounded, RKey.logoScreen),
      if (has(RKey.ecoToggle)) t('Эко / Норм', Icons.brightness_6_rounded, RKey.ecoToggle),
    ];

    final zoom = <Widget>[
      if (has(RKey.zoomIn)) t('Зум +', Icons.zoom_in_rounded, RKey.zoomIn),
      if (has(RKey.zoomOut)) t('Зум −', Icons.zoom_out_rounded, RKey.zoomOut),
      if (has(RKey.focusIn)) t('Фокус +', Icons.center_focus_strong_rounded, RKey.focusIn),
      if (has(RKey.focusOut)) t('Фокус −', Icons.center_focus_weak_rounded, RKey.focusOut),
      if (has(RKey.keystoneUp)) t('Трапеция +', Icons.expand_less_rounded, RKey.keystoneUp),
      if (has(RKey.keystoneDown)) t('Трапеция −', Icons.expand_more_rounded, RKey.keystoneDown),
    ];

    final sound = <Widget>[
      if (has(RKey.volDown)) t('Тише', Icons.volume_down_rounded, RKey.volDown),
      if (has(RKey.volUp)) t('Громче', Icons.volume_up_rounded, RKey.volUp),
      if (has(RKey.mute)) t('Без звука', Icons.volume_off_rounded, RKey.mute),
      if (!has(RKey.mute) && has(RKey.soundMuteOn)) t('Без звука', Icons.volume_off_rounded, RKey.soundMuteOn),
      if (!has(RKey.mute) && has(RKey.soundMuteOff)) t('Со звуком', Icons.volume_up_rounded, RKey.soundMuteOff),
    ];

    final power = <Widget>[
      if (has(RKey.powerOn)) t('Включить', Icons.power_settings_new_rounded, RKey.powerOn, color: Pal.green),
      if (has(RKey.powerOff)) t('Выключить', Icons.power_off_rounded, RKey.powerOff, color: Pal.red),
      if (has(RKey.power) && !(has(RKey.powerOn) && has(RKey.powerOff)))
        t('Вкл / Выкл', Icons.power_settings_new_rounded, RKey.power, color: Pal.red),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (info != null)
          Glass(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(info.title, style: T.headline),
                if (info.lampHours != null) Text('Лампа: ${info.lampHours} ч', style: T.sub),
                if (info.filterHours != null) Text('Фильтр: ${info.filterHours} ч', style: T.sub),
                for (final p in info.problems) Text(p, style: const TextStyle(color: Pal.red)),
              ],
            ),
          ),
        if (power.isNotEmpty) ...[const SectionTitle('Питание'), TileGrid(children: power)],
        if (picture.isNotEmpty) ...[const SectionTitle('Картинка'), TileGrid(children: picture)],
        if (zoom.isNotEmpty) ...[const SectionTitle('Зум, фокус, трапеция'), TileGrid(children: zoom)],
        if (sound.isNotEmpty) ...[const SectionTitle('Звук'), TileGrid(children: sound)],
        if (inputs.isNotEmpty) ...[const SectionTitle('Вход (откуда картинка)'), TileGrid(children: inputs)],
        if (has.any(const [RKey.up, RKey.down, RKey.menu])) ...[
          const SectionTitle('Меню проектора'),
          _dpad(has, press),
          const SizedBox(height: 16),
          GlassLayer(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                if (has(RKey.back)) KeyBtn(icon: Icons.arrow_back_rounded, onTap: () => press(RKey.back), label: 'Назад'),
                if (has(RKey.menu)) KeyBtn(icon: Icons.menu_rounded, onTap: () => press(RKey.menu), label: 'Меню'),
                if (has(RKey.home)) KeyBtn(icon: Icons.home_rounded, onTap: () => press(RKey.home), label: 'Домой'),
              ],
            ),
          ),
        ],
        if (pj != null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: TextButton.icon(
              onPressed: () => pj.connect(),
              icon: const Icon(Icons.refresh_rounded),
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
    final open = driver.device.isProjector;
    return _expander(context, 'Все кнопки пульта (${names.length})', open: open, [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final n in names)
            Pressable(
              onTap: () => driver.pressNamed(n),
              scale: 0.92,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(color: Pal.surface2, borderRadius: BorderRadius.circular(Pal.r(18))),
                child: Text(irLabel(n), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: Pal.text)),
              ),
            ),
        ],
      ),
      const SizedBox(height: 8),
    ]);
  }
}
