// Экран «Приколы на экран»: картинки, анимации, звуки, видео — на телевизор, проектор или телефон.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../drivers/driver.dart';
import '../models.dart';
import '../ui/kit.dart';
import '../util/phone.dart';
import '../util/scanner.dart';
import 'animations.dart';
import 'cast.dart';
import 'dlna.dart';
import 'fullscreen.dart';
import 'media_server.dart';
import 'pictures.dart';
import 'sounds.dart';

enum ScreenKind { phone, cast, dlna }

class ScreenTarget {
  final String name;
  final String ip;
  final ScreenKind kind;
  final DlnaRenderer? dlna;
  ScreenTarget(this.name, this.ip, this.kind, [this.dlna]);
}

final ScreenTarget phoneTarget = ScreenTarget('Этот телефон (на весь экран)', '', ScreenKind.phone);

class ShowScreen extends StatefulWidget {
  const ShowScreen({super.key, this.preferIp, this.embedded = false, this.initialTab = 0});
  final String? preferIp;

  /// 0 — Лучшее, 1 — Картинки, 2 — Анимации, 3 — Звуки, 4 — Своё.
  final int initialTab;

  /// Вкладка на главном экране (снизу парящее меню — оставляем место).
  final bool embedded;

  @override
  State<ShowScreen> createState() => _ShowScreenState();
}

class _ShowScreenState extends State<ShowScreen> {
  final List<ScreenTarget> _targets = <ScreenTarget>[phoneTarget];
  ScreenTarget _target = phoneTarget;
  bool _dlnaSearching = false;
  bool _busy = false;
  String _status = '';
  CastSession? _cast;
  AudioPlayer? _player;
  int _show = 0;
  final NetScan _net = NetScan.instance;

  @override
  void initState() {
    super.initState();
    _net.castIps.addListener(_onCasts);
    _onCasts();
    _scan();
  }

  @override
  void dispose() {
    _net.castIps.removeListener(_onCasts);
    _show++;
    _cast?.close();
    _player?.dispose();
    super.dispose();
  }

  void _onCasts() {
    for (final ip in _net.castIps.value) {
      _add(ScreenTarget('Экран с Chromecast (.${ip.split('.').last})', ip, ScreenKind.cast));
      castName(ip).then((n) {
        if (n == null || !mounted) return;
        setState(() {
          final i = _targets.indexWhere((t) => t.ip == ip && t.kind == ScreenKind.cast);
          if (i >= 0) {
            final old = _targets[i];
            final upd = ScreenTarget(n, ip, ScreenKind.cast);
            _targets[i] = upd;
            if (identical(_target, old)) _target = upd;
          }
        });
      });
    }
  }

  void _add(ScreenTarget t) {
    if (!mounted) return;
    setState(() {
      final same = _targets.indexWhere((x) => x.ip == t.ip && x.kind != ScreenKind.phone);
      if (same >= 0) {
        if (t.kind == ScreenKind.cast && _targets[same].kind == ScreenKind.dlna) {
          if (identical(_target, _targets[same])) _target = t;
          _targets[same] = t;
        }
      } else {
        _targets.add(t);
      }
      final pref = widget.preferIp;
      if (pref != null && pref == t.ip && identical(_target, phoneTarget)) _target = t;
    });
  }

  Future<void> _scan() async {
    if (_dlnaSearching) return;
    setState(() => _dlnaSearching = true);
    _net.scan(force: _targets.length <= 1);
    try {
      final list = await discoverDlna();
      for (final r in list) {
        _add(ScreenTarget(r.name, r.ip, ScreenKind.dlna, r));
      }
    } catch (_) {}
    if (mounted) setState(() => _dlnaSearching = false);
  }

  String _errorText(Object e) {
    if (e is RemoteError) return e.message;
    if (e is TimeoutException) return 'Экран не отвечает. Он включён и в той же Wi-Fi сети?';
    return 'Не получилось показать. Проверь, что экран включён, и попробуй ещё раз.';
  }

  /// Отправить готовый файл на выбранный экран (не телефон).
  Future<void> _sendRemote(Uint8List? bytes, String mime, {String? path}) async {
    final t = _target;
    final url = path != null
        ? await MediaServer.instance.publishFile(path, mime, t.ip)
        : await MediaServer.instance.publish(bytes!, mime, t.ip);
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
  }

  Future<void> _picture(String label, Future<Uint8List> Function() make) async {
    _show++;
    setState(() {
      _busy = true;
      _status = 'Готовлю…';
    });
    try {
      final png = await make();
      if (_target.kind == ScreenKind.phone) {
        if (mounted) {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => FullscreenScreen(image: png)));
        }
        _status = '';
      } else {
        await _sendRemote(png, 'image/png');
        _status = 'На экране: $label ✅';
        Haptics.success();
        Storage.instance.log('🖼️', '$label → ${_target.name}');
      }
    } catch (e) {
      _status = '';
      if (mounted) snack(context, _errorText(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _sound(SoundFx s) async {
    setState(() => _busy = true);
    try {
      final wav = cachedWav(s);
      if (_target.kind == ScreenKind.phone) {
        final p = _player ??= AudioPlayer();
        await p.stop();
        await p.play(BytesSource(wav));
        _status = '🔊 Играет на телефоне: ${s.title}';
        Storage.instance.log(s.emoji, s.title);
      } else {
        await _sendRemote(wav, 'audio/wav');
        _status = '🔊 Играет на экране: ${s.title}';
        Storage.instance.log(s.emoji, '${s.title} → ${_target.name}');
      }
    } catch (e) {
      if (mounted) snack(context, _errorText(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  void _anim(AnimFx a) {
    if (_target.kind != ScreenKind.phone) {
      snack(context, 'Анимации идут через «📱 Этот телефон» + трансляцию экрана. Переключаю.');
      setState(() => _target = phoneTarget);
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => FullscreenScreen(anim: a)));
  }

  Future<void> _photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    await _picture('фото', () => renderPhoto(bytes));
  }

  Future<void> _video() async {
    final x = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (x == null) return;
    if (_target.kind == ScreenKind.phone) {
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => FullscreenScreen(videoPath: x.path)));
      return;
    }
    setState(() {
      _busy = true;
      _status = 'Отправляю видео…';
    });
    try {
      final lower = x.path.toLowerCase();
      final mime = lower.endsWith('.mov')
          ? 'video/quicktime'
          : lower.endsWith('.webm')
              ? 'video/webm'
              : lower.endsWith('.3gp')
                  ? 'video/3gpp'
                  : 'video/mp4';
      await _sendRemote(null, mime, path: x.path);
      _status = '🎬 Видео на экране. Не закрывай приложение, пока смотрите.';
    } catch (e) {
      _status = '';
      if (mounted) snack(context, _errorText(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _text() async {
    final t = await askText(context, 'Свой текст на экран', 'Например: Привет, класс! 👋');
    if (t == null) return;
    await _picture('текст', () => renderCard(Prank('', t, const Color(0xFF311B92))));
  }

  Future<void> _countdown() async {
    if (_target.kind == ScreenKind.phone) {
      _anim(animations.firstWhere((a) => a.title.startsWith('Бомба')));
      return;
    }
    final my = ++_show;
    setState(() => _status = 'Обратный отсчёт…');
    try {
      for (var i = 10; i >= 0 && my == _show; i--) {
        final started = DateTime.now();
        await _sendRemote(
            await renderNumber('$i', i <= 3 ? const Color(0xFFC62828) : const Color(0xFF283593)), 'image/png');
        final spent = DateTime.now().difference(started).inMilliseconds;
        if (spent < 1500) await Future<void>.delayed(Duration(milliseconds: 1500 - spent));
      }
      if (my == _show) await _sendRemote(await renderNumber('БУМ! 💥', const Color(0xFFFF6F00)), 'image/png');
    } catch (e) {
      if (mounted) snack(context, _errorText(e));
    }
  }

  Future<void> _remove() async {
    _show++;
    await _player?.stop();
    final t = _target;
    try {
      if (t.kind == ScreenKind.cast) {
        await _cast?.stop();
      } else if (t.kind == ScreenKind.dlna) {
        await dlnaStop(t.dlna!);
      }
      if (mounted) setState(() => _status = '');
    } catch (e) {
      if (mounted) snack(context, _errorText(e));
    }
  }

  // ---------- Внешний вид ----------

  String _short(ScreenTarget t) => t.kind == ScreenKind.phone ? 'Телефон' : t.name;

  Widget _targetButton() {
    final phone = _target.kind == ScreenKind.phone;
    return Pressable(
      onTap: _targetSheet,
      scale: 0.94,
      child: GlassShape(
        radius: 20,
        height: 40,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(phone ? Icons.smartphone_rounded : Icons.cast_rounded, size: 18, color: Pal.accentLight),
              const SizedBox(width: 7),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Text(_short(_target),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
              ),
              Icon(Icons.expand_more_rounded, size: 20, color: Pal.muted),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _targetSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Pal.sheet,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Pal.r(28)))),
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(width: 36, height: 5, decoration: BoxDecoration(color: Pal.surface3, borderRadius: BorderRadius.circular(Pal.r(3)))),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: Text('Куда показать', style: T.title)),
                    if (_net.progress.value != null || _dlnaSearching)
                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    else
                      IconButton(
                        onPressed: () {
                          _scan();
                          setSheet(() {});
                        },
                        icon: Icon(Icons.refresh_rounded, color: Pal.muted),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Group(children: [
                  for (final t in _targets)
                    Cell(
                      icon: t.kind == ScreenKind.phone ? Icons.smartphone_rounded : Icons.cast_rounded,
                      color: t.kind == ScreenKind.phone ? Pal.green : Pal.accent,
                      title: t.kind == ScreenKind.phone ? 'Этот телефон' : t.name,
                      chevron: false,
                      trailing: identical(_target, t) ? Icon(Icons.check_rounded, color: Pal.accentLight) : null,
                      onTap: () {
                        setState(() => _target = t);
                        Navigator.pop(c);
                      },
                    ),
                ]),
                const SizedBox(height: 16),
                Text('Телефон → проектор', style: T.headline),
                const SizedBox(height: 10),
                pair(
                  WideBtn(
                    text: 'iProjection',
                    icon: Icons.cast_connected_rounded,
                    color: Pal.brand,
                    onTap: () async {
                      final ok = await Phone.openApp('com.epson.iprojection', match: 'iprojection');
                      if (!ok && mounted) snack(context, 'iProjection не открылся');
                    },
                  ),
                  WideBtn(text: 'Трансляция', icon: Icons.screen_share_rounded, onTap: Phone.openCastSettings),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(String emoji, String title, Color bg, VoidCallback onTap, {Color fg = Colors.white, String? fav}) {
    final isFav = fav != null && Storage.instance.isFavorite(fav);
    final hsl = HSLColor.fromColor(bg);
    final dark = hsl.withLightness((hsl.lightness * 0.55).clamp(0.0, 1.0).toDouble()).toColor();
    return Pressable(
      scale: 0.92,
      onTap: _busy ? null : onTap,
      onLongPress: fav == null
          ? null
          : () {
              Storage.instance.toggleFavorite(fav);
              snack(context, Storage.instance.isFavorite(fav) ? '⭐ Добавлено в избранное' : 'Убрано из избранного');
              setState(() {});
            },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Pal.r(20)),
          color: Color.alphaBlend(bg.withAlpha(bg.a < 0.5 ? 40 : 70), Pal.surface),
          border: Border.all(color: Pal.line, width: 0.7),
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(6),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 28)),
                    const SizedBox(height: 4),
                    Text(title,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Pal.text, fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
            if (isFav) const Positioned(top: 5, right: 6, child: Text('⭐', style: TextStyle(fontSize: 12))),
          ],
        ),
      ),
    );
  }

  Widget _picTile(PicFx p) => _tile(p.emoji, p.title, p.bg, () => _picture(p.title, p.make), fav: 'pic:${p.title}');

  static final Map<String, Uint8List> _pngCache = <String, Uint8List>{};

  Widget _textTile(Prank p) => _tile(
        p.emoji,
        p.text,
        p.bg,
        () => _picture(p.text, () async => _pngCache[p.text] ??= await renderCard(p)),
        fg: p.fg,
        fav: 'txt:${p.text}',
      );

  Widget _animTile(AnimFx a) => _tile(a.emoji, a.title, a.bg, () => _anim(a), fav: 'anim:${a.title}');

  Widget _soundTile(SoundFx s, {bool fart = false}) =>
      _tile(s.emoji, s.title, fart ? const Color(0xFF7C4A2D) : const Color(0xFF3B3F6B), () => _sound(s), fav: 'snd:${s.title}');

  Widget _favTab() {
    final favs = Storage.instance.favorites.value;
    final tiles = <Widget>[
      for (final p in [...specialPics, ...morePics])
        if (favs.contains('pic:${p.title}')) _picTile(p),
      for (final p in pranks)
        if (favs.contains('txt:${p.text}')) _textTile(p),
      for (final a in animations)
        if (favs.contains('anim:${a.title}')) _animTile(a),
      for (final s in fartFx)
        if (favs.contains('snd:${s.title}')) _soundTile(s, fart: true),
      for (final s in soundFx)
        if (favs.contains('snd:${s.title}')) _soundTile(s),
    ];
    final rnd = math.Random();
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, _bottomPad),
      children: [
        SizedBox(
          height: 84,
          child: BigTile(
            emoji: '🎲',
            title: 'Случайный прикол',
            subtitle: 'Картинка, анимация или звук',
            colors: Pal.gFun,
            onTap: () {
              final all = [...specialPics, ...morePics];
              switch (rnd.nextInt(3)) {
                case 0:
                  {
                    final p = all[rnd.nextInt(all.length)];
                    _picture(p.title, p.make);
                  }
                case 1:
                  _anim(animations[rnd.nextInt(animations.length)]);
                default:
                  _sound(fartFx[rnd.nextInt(fartFx.length)]);
              }
            },
          ),
        ),
        const SectionTitle('Избранное'),
        if (tiles.isEmpty)
          Glass(
            child: Row(
              children: [
                Icon(Icons.star_outline_rounded, color: Pal.yellow),
                SizedBox(width: 10),
                Expanded(child: Text('Удерживайте прикол — он появится здесь', style: T.sub)),
              ],
            ),
          )
        else
          _grid(tiles),
      ],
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
        padding: EdgeInsets.fromLTRB(16, 4, 16, _bottomPad),
        children: [
          const SectionTitle('🤯 Обманки для проектора и ТВ'),
          _grid([
            for (final p in [...specialPics, ...morePics]) _picTile(p),
          ]),
          const SectionTitle('😄 Надписи'),
          _grid([
            for (final p in pranks) _textTile(p),
          ]),
        ],
      );

  Widget _animTab() => ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, _bottomPad),
        children: [
          _grid([for (final a in animations) _animTile(a)]),
        ],
      );

  Widget _soundsTab() => ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, _bottomPad),
        children: [
          const SectionTitle('💨 Пердёж'),
          _grid([for (final s in fartFx) _soundTile(s, fart: true)]),
          const SectionTitle('🎵 Остальные звуки'),
          _grid([for (final s in soundFx) _soundTile(s)]),
        ],
      );

  Widget _ownTab() => ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, _bottomPad),
        children: [
          WideBtn(text: 'Фото из галереи', emoji: '📷', color: Pal.brand, onTap: _busy ? () {} : _photo),
          const SizedBox(height: 10),
          WideBtn(text: 'Видео из галереи', emoji: '🎬', color: const Color(0xFFC62828), onTap: _busy ? () {} : _video),
          const SizedBox(height: 10),
          WideBtn(text: 'Свой текст крупно', emoji: '✍️', color: Pal.blue, onTap: _busy ? () {} : _text),
          const SizedBox(height: 10),
          WideBtn(text: 'Обратный отсчёт 10…0', emoji: '⏱️', onTap: _countdown),
        ],
      );

  double get _bottomPad => widget.embedded ? 180 : 100;

  @override
  Widget build(BuildContext context) {
    final playing = _busy || _status.isNotEmpty;
    return DefaultTabController(
      length: 5,
      initialIndex: widget.initialTab.clamp(0, 4).toInt(),
      child: Scaffold(
        appBar: AppBar(
          title: Text('Приколы', style: T.large),
          toolbarHeight: 64,
          centerTitle: false,
          actions: [Padding(padding: const EdgeInsets.only(right: 14), child: GlassLayer(child: _targetButton()))],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: BoxDecoration(
              borderRadius: BorderRadius.circular(Pal.r(16)),
              color: Pal.fill,
            ),
            labelColor: Pal.text,
            unselectedLabelColor: Pal.muted,
            labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontFamily: 'Inter'),
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            onTap: (_) => Haptics.select(),
            tabs: const [
              Tab(text: '  Лучшее  '),
              Tab(text: '  Картинки  '),
              Tab(text: '  Анимации  '),
              Tab(text: '  Звуки  '),
              Tab(text: '  Своё  '),
            ],
          ),
        ),
        body: Stack(
          children: [
            Positioned.fill(
              child: TabBarView(children: [_favTab(), _picturesTab(), _animTab(), _soundsTab(), _ownTab()]),
            ),
            if (playing)
              Positioned(
                left: 16,
                right: 16,
                bottom: (widget.embedded ? 96 : 16) + MediaQuery.of(context).padding.bottom,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                  decoration: BoxDecoration(
                    color: Pal.surface3,
                    borderRadius: BorderRadius.circular(Pal.r(22)),
                    border: Border.all(color: Pal.line),
                  ),
                  child: Row(
                    children: [
                      if (_busy) ...[
                        const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(cleanTitle(_status.isEmpty ? 'Готовлю…' : _status),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
                      ),
                      Pressable(
                        onTap: () async {
                          await _remove();
                          if (mounted) setState(() => _status = '');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(color: Pal.red, borderRadius: BorderRadius.circular(Pal.r(16))),
                          child: const Text('Стоп', style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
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
