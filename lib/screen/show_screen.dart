// Экран «Картинки и звуки на экран»: приколы, звуки, своё фото и текст.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../drivers/driver.dart';
import '../ui/kit.dart';
import '../util/scanner.dart';
import 'cast.dart';
import 'dlna.dart';
import 'media_server.dart';
import 'pictures.dart';
import 'sounds.dart';

enum ScreenKind { cast, dlna }

class ScreenTarget {
  final String name;
  final String ip;
  final ScreenKind kind;
  final DlnaRenderer? dlna;
  ScreenTarget(this.name, this.ip, this.kind, [this.dlna]);
}

Future<void> _scanCast(void Function(ScreenTarget t) onFound) async {
  final prefixes = await localPrefixes();
  final ips = <String>[
    for (final p in prefixes)
      for (var i = 1; i < 255; i++) '$p$i',
  ];
  var index = 0;
  Future<void> worker() async {
    while (index < ips.length) {
      final ip = ips[index];
      index++;
      if (await isPortOpen(ip, 8009)) {
        final name = await castName(ip);
        onFound(ScreenTarget(name ?? 'Экран с Chromecast (.${ip.split('.').last})', ip, ScreenKind.cast));
      }
    }
  }

  await Future.wait(List.generate(48, (_) => worker()));
}

Future<void> _scanDlna(void Function(ScreenTarget t) onFound) async {
  final list = await discoverDlna();
  for (final r in list) {
    onFound(ScreenTarget(r.name, r.ip, ScreenKind.dlna, r));
  }
}

class ShowScreen extends StatefulWidget {
  const ShowScreen({super.key, this.preferIp});
  final String? preferIp;

  @override
  State<ShowScreen> createState() => _ShowScreenState();
}

class _ShowScreenState extends State<ShowScreen> {
  final List<ScreenTarget> _targets = <ScreenTarget>[];
  ScreenTarget? _target;
  bool _scanning = false;
  bool _busy = false;
  String _status = '';
  CastSession? _cast;
  int _show = 0; // для остановки слайд-шоу/отсчёта

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    _show++;
    _cast?.close();
    super.dispose();
  }

  void _add(ScreenTarget t) {
    if (!mounted) return;
    setState(() {
      final same = _targets.indexWhere((x) => x.ip == t.ip);
      if (same >= 0) {
        if (t.kind == ScreenKind.cast && _targets[same].kind == ScreenKind.dlna) {
          if (identical(_target, _targets[same])) _target = t;
          _targets[same] = t;
        }
      } else {
        _targets.add(t);
      }
      if (_target == null && (widget.preferIp == null || widget.preferIp == t.ip)) _target = t;
    });
  }

  Future<void> _scan() async {
    if (_scanning) return;
    setState(() {
      _scanning = true;
      _targets.clear();
      _target = null;
    });
    try {
      await Future.wait([_scanCast(_add), _scanDlna(_add)]);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _scanning = false;
      if (_target == null && _targets.isNotEmpty) _target = _targets.first;
    });
  }

  String _errorText(Object e) {
    if (e is RemoteError) return e.message;
    if (e is TimeoutException) return 'Экран не отвечает. Он включён и в той же Wi-Fi сети?';
    return 'Не получилось показать. Проверь, что экран включён, и попробуй ещё раз.';
  }

  /// Отправить на экран готовый файл.
  Future<bool> _send(Uint8List bytes, String mime) async {
    final t = _target;
    if (t == null) {
      snack(context, 'Сначала выбери экран вверху 👆');
      return false;
    }
    final url = await MediaServer.instance.publish(bytes, mime, t.ip);
    if (t.kind == ScreenKind.cast) {
      var c = _cast;
      if (c == null || c.ip != t.ip || !c.isOpen) {
        c?.close();
        c = CastSession(t.ip);
        _cast = c;
      }
      await c.show(url, mime);
    } else {
      await dlnaShow(t.dlna!, url, mime);
    }
    return true;
  }

  Future<void> _do(String label, Future<Uint8List> Function() make, {String mime = 'image/png'}) async {
    if (_target == null) {
      snack(context, 'Сначала выбери экран вверху 👆');
      return;
    }
    _show++;
    setState(() {
      _busy = true;
      _status = 'Отправляю…';
    });
    try {
      final bytes = await make();
      if (await _send(bytes, mime)) _status = 'На экране: $label ✅';
    } catch (e) {
      _status = '';
      if (mounted) snack(context, _errorText(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    await _do('фото', () => renderPhoto(bytes));
  }

  Future<void> _text() async {
    final t = await askText(context, 'Свой текст на экран', 'Например: Привет, класс! 👋');
    if (t == null) return;
    await _do('текст', () => renderCard(Prank('', t, const Color(0xFF311B92))));
  }

  Future<void> _countdown() async {
    if (_target == null) {
      snack(context, 'Сначала выбери экран вверху 👆');
      return;
    }
    final my = ++_show;
    setState(() => _status = 'Обратный отсчёт…');
    try {
      for (var i = 10; i >= 0 && my == _show; i--) {
        final started = DateTime.now();
        await _send(await renderNumber('$i', i <= 3 ? const Color(0xFFC62828) : const Color(0xFF283593)), 'image/png');
        final spent = DateTime.now().difference(started).inMilliseconds;
        if (spent < 1500) await Future<void>.delayed(Duration(milliseconds: 1500 - spent));
      }
      if (my == _show) {
        await _send(await renderNumber('БУМ! 💥', const Color(0xFFFF6F00)), 'image/png');
        if (mounted) setState(() => _status = 'Отсчёт закончен 💥');
      }
    } catch (e) {
      if (mounted) snack(context, _errorText(e));
    }
  }

  Future<void> _slideshow() async {
    if (_target == null) {
      snack(context, 'Сначала выбери экран вверху 👆');
      return;
    }
    final my = ++_show;
    setState(() => _status = 'Слайд-шоу приколов (меняется каждые 6 секунд)…');
    try {
      var i = 0;
      while (my == _show && mounted) {
        await _send(await renderCard(pranks[i % pranks.length]), 'image/png');
        i++;
        for (var w = 0; w < 30 && my == _show; w++) {
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
      }
    } catch (e) {
      if (mounted) snack(context, _errorText(e));
    }
  }

  Future<void> _remove() async {
    _show++;
    final t = _target;
    if (t == null) return;
    try {
      if (t.kind == ScreenKind.cast) {
        await _cast?.stop();
      } else {
        await dlnaStop(t.dlna!);
      }
      if (mounted) setState(() => _status = 'Убрано с экрана.');
    } catch (e) {
      if (mounted) snack(context, _errorText(e));
    }
  }

  Widget _targetPicker() {
    return Box(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('📺 Куда показать', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
              const Spacer(),
              if (_scanning)
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              else
                TextButton(onPressed: _scan, child: const Text('Искать')),
            ],
          ),
          if (_targets.isEmpty && !_scanning)
            const Text(
              'Не нашёл экранов. Картинки принимают телевизоры и проекторы с Chromecast '
              '(Xiaomi TV, Google TV, проекторы на Android) или DLNA (Samsung, LG, Sony…). '
              'Простой проектор без «умной» начинки сам картинку принять не может.',
              style: TextStyle(color: Pal.muted, fontSize: 12.5),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final t in _targets)
                ChoiceChip(
                  label: Text('${t.name} • ${t.kind == ScreenKind.cast ? 'Cast' : 'DLNA'}'),
                  selected: identical(_target, t),
                  onSelected: (_) => setState(() => _target = t),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tile(String emoji, String title, Color bg, VoidCallback onTap, {Color fg = Colors.white}) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _busy
            ? null
            : () {
                tap();
                onTap();
              },
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 30)),
              const SizedBox(height: 4),
              Text(title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _grid(List<Widget> children) => GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        padding: const EdgeInsets.only(top: 8),
        children: children,
      );

  Widget _picturesTab() => ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
        children: [
          const SectionTitle('🤯 Обманки'),
          _grid([for (final p in specialPics) _tile(p.emoji, p.title, p.bg, () => _do(p.title, p.make))]),
          const SectionTitle('😄 Надписи'),
          _grid([
            for (final p in pranks) _tile(p.emoji, p.text, p.bg, () => _do(p.text, () => renderCard(p)), fg: p.fg),
          ]),
        ],
      );

  Widget _soundsTab() => ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
        children: [
          const SizedBox(height: 8),
          const Text('Звук играет из динамиков телевизора 🔊', style: TextStyle(color: Pal.muted)),
          _grid([
            for (final s in soundFx)
              _tile(s.emoji, s.title, Pal.card2, () => _do(s.title, () async => toWav(s.make()), mime: 'audio/wav')),
          ]),
        ],
      );

  Widget _ownTab() => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
        children: [
          WideBtn(text: 'Фото из галереи', emoji: '📷', color: Pal.accent, onTap: _busy ? () {} : _photo),
          const SizedBox(height: 10),
          WideBtn(text: 'Свой текст крупно', emoji: '✍️', color: Pal.blue, onTap: _busy ? () {} : _text),
          const SizedBox(height: 10),
          WideBtn(text: 'Обратный отсчёт 10…0', emoji: '⏱️', onTap: _countdown),
          const SizedBox(height: 10),
          WideBtn(text: 'Слайд-шоу приколов', emoji: '🎞️', onTap: _slideshow),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('🖼️ На экран'),
          bottom: const TabBar(tabs: [Tab(text: 'Картинки'), Tab(text: 'Звуки'), Tab(text: 'Своё')]),
        ),
        body: Column(
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: _targetPicker()),
            if (_busy) const LinearProgressIndicator(),
            Expanded(child: TabBarView(children: [_picturesTab(), _soundsTab(), _ownTab()])),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                color: Pal.card,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(_status.isEmpty ? 'Выбери прикол 👆' : _status,
                          maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _remove,
                      icon: const Icon(Icons.cancel_presentation),
                      label: const Text('Убрать'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
