// Пульт приколов для телефона друга.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../drivers/phone_driver.dart';
import '../models.dart';
import '../screen/animations.dart';
import '../screen/pictures.dart';
import '../screen/sounds.dart';
import 'kit.dart';

class PhonePad extends StatefulWidget {
  const PhonePad({super.key, required this.driver});
  final PhoneDriver driver;

  @override
  State<PhonePad> createState() => _PhonePadState();
}

class _PhonePadState extends State<PhonePad> {
  Timer? _auto;
  final Random _rnd = Random();

  @override
  void dispose() {
    _auto?.cancel();
    super.dispose();
  }

  Future<void> _p(String type, [String id = '']) async {
    final ok = await widget.driver.prank(type, id);
    if (ok) {
      Haptics.success();
      Storage.instance.log('😈', '${id.isEmpty ? type : id} → ${widget.driver.device.name}');
      if (mounted) snack(context, 'Отправлено 😈');
    } else {
      Haptics.error();
      if (mounted) snack(context, 'Телефон друга не отвечает. Пусть откроет «📲 Принять».');
    }
  }

  void _toggleAuto() {
    if (_auto != null) {
      _auto?.cancel();
      setState(() => _auto = null);
      return;
    }
    void schedule() {
      _auto = Timer(Duration(seconds: 15 + _rnd.nextInt(40)), () {
        widget.driver.prank('sound', fartFx[_rnd.nextInt(fartFx.length)].title);
        if (mounted && _auto != null) schedule();
      });
    }

    setState(schedule);
  }

  Widget _tile(String emoji, String title, Color bg, VoidCallback onTap) {
    return Pressable(
      onTap: onTap,
      scale: 0.92,
      child: Container(
        decoration: BoxDecoration(
          color: Color.alphaBlend(bg.withAlpha(bg.a < 0.5 ? 40 : 70), Pal.surface),
          borderRadius: BorderRadius.circular(Pal.r(18)),
          border: Border.all(color: Pal.line, width: 0.7),
        ),
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 26)),
            const SizedBox(height: 4),
            Text(title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Pal.text, fontSize: 11.5, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _grid(List<Widget> c) => GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        children: c,
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('⚡ Быстро'),
        _grid([
          _tile('💨', 'Случайный пук', const Color(0xFF6D4C41),
              () => _p('sound', fartFx[_rnd.nextInt(fartFx.length)].title)),
          _tile('📳', 'Вибрация', Pal.card2, () => _p('vibrate')),
          _tile('🔦', 'Фонарик мигает', Pal.card2, () => _p('torch')),
          _tile('⚡', 'Вспышка экрана', Pal.card2, () => _p('flash')),
          _tile('🔊', 'Громкость 85%', Pal.card2, () => _p('volume')),
          _tile('⏹️', 'Убрать всё', Pal.red, () => _p('stop')),
        ]),
        const SizedBox(height: 10),
        WideBtn(
          text: _auto == null ? 'Пердящий телефон: ВЫКЛ' : 'Пердящий телефон: ВКЛ (пук каждые 15–55 сек)',
          emoji: '🤣',
          color: _auto == null ? null : const Color(0xFF6D4C41),
          onTap: _toggleAuto,
        ),
        const SizedBox(height: 10),
        WideBtn(
          text: 'Написать на экране друга',
          emoji: '✍️',
          color: Pal.blue,
          onTap: () async {
            final t = await askText(context, 'Текст на экран друга', 'Например: Я знаю, что ты съел конфету 🍬');
            if (t != null) await _p('text', t);
          },
        ),
        const SectionTitle('💨 Пердёж'),
        _grid([for (final s in fartFx) _tile(s.emoji, s.title, const Color(0xFF5D4037), () => _p('sound', s.title))]),
        const SectionTitle('🎵 Звуки'),
        _grid([for (final s in soundFx) _tile(s.emoji, s.title, Pal.card2, () => _p('sound', s.title))]),
        const SectionTitle('🎞️ Анимации'),
        _grid([for (final a in animations) _tile(a.emoji, a.title, a.bg, () => _p('anim', a.title))]),
        const SectionTitle('🤯 Обманки'),
        _grid([
          for (final p in [...specialPics, ...morePics]) _tile(p.emoji, p.title, p.bg, () => _p('pic', p.title)),
        ]),
        const SectionTitle('😄 Надписи'),
        _grid([for (final p in pranks) _tile(p.emoji, p.text, p.bg, () => _p('pic', p.text))]),
      ],
    );
  }
}
