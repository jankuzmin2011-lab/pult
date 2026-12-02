// Экран на телефоне друга: ждёт приколы и показывает их.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../screen/animations.dart';
import '../screen/sounds.dart';
import '../ui/kit.dart';
import '../util/phone.dart';
import 'catalog.dart';
import 'receiver.dart';

class ReceiverScreen extends StatefulWidget {
  const ReceiverScreen({super.key});

  @override
  State<ReceiverScreen> createState() => _ReceiverScreenState();
}

class _ReceiverScreenState extends State<ReceiverScreen> {
  final Receiver _rx = Receiver.instance;
  final AudioPlayer _audio = AudioPlayer();
  Uint8List? _image;
  AnimFx? _anim;
  Color? _flash;
  String _ip = '';
  String? _error;
  int _job = 0;

  @override
  void initState() {
    super.initState();
    Phone.keepScreenOn(true);
    _rx.last.addListener(_onCommand);
    _start();
  }

  Future<void> _start() async {
    try {
      await _rx.start();
      final ifs = await NetworkInterface.list(type: InternetAddressType.IPv4);
      for (final i in ifs) {
        for (final a in i.addresses) {
          if (a.address.startsWith('192.168.') || a.address.startsWith('10.') || a.address.startsWith('172.')) {
            _ip = a.address;
          }
        }
      }
    } catch (e) {
      _error = 'Не получилось включить приём: $e';
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _rx.last.removeListener(_onCommand);
    _rx.stop();
    _audio.dispose();
    Phone.torch(false);
    Phone.keepScreenOn(false);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _clear() {
    _job++;
    _audio.stop();
    Phone.torch(false);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    setState(() {
      _image = null;
      _anim = null;
      _flash = null;
    });
  }

  void _fullscreen() => SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  Future<void> _onCommand() async {
    final c = _rx.last.value;
    if (c == null || !mounted) return;
    final job = ++_job;
    switch (c.type) {
      case 'sound':
        {
          final s = soundById(c.id);
          if (s != null) {
            await _audio.stop();
            await _audio.play(BytesSource(cachedWav(s)));
          }
        }
      case 'pic':
        {
          final f = pictureById(c.id);
          if (f != null) {
            final img = await f;
            if (!mounted || job != _job) return;
            _fullscreen();
            setState(() {
              _anim = null;
              _image = img;
            });
          }
        }
      case 'text':
        {
          final img = await textCard(c.id);
          if (!mounted || job != _job) return;
          _fullscreen();
          setState(() {
            _anim = null;
            _image = img;
          });
        }
      case 'anim':
        {
          final a = animById(c.id);
          if (a != null) {
            _fullscreen();
            setState(() {
              _image = null;
              _anim = a;
            });
          }
        }
      case 'vibrate':
        for (var i = 0; i < 3 && job == _job; i++) {
          await Phone.vibrate(500);
          await Future<void>.delayed(const Duration(milliseconds: 800));
        }
      case 'torch':
        for (var i = 0; i < 8 && job == _job; i++) {
          await Phone.torch(i.isEven);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
        await Phone.torch(false);
      case 'flash':
        for (var i = 0; i < 8 && job == _job && mounted; i++) {
          setState(() => _flash = i.isEven ? Colors.white : Colors.black);
          await Future<void>.delayed(const Duration(milliseconds: 180));
        }
        if (mounted) setState(() => _flash = null);
      case 'volume':
        await Phone.mediaVolume(85);
      case 'stop':
        _clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final showing = _image != null || _anim != null || _flash != null;
    if (showing) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: _clear,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_image != null) Image.memory(_image!, fit: BoxFit.contain, gaplessPlayback: true),
              if (_anim != null) AnimView(fx: _anim!),
              if (_flash != null) Container(color: _flash),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Принимаю приколы', style: T.headline), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 10),
          const Center(child: Text('😈', style: TextStyle(fontSize: 90))),
          const SizedBox(height: 10),
          Center(
            child: Text(_rx.running ? 'Готов! Жду приколы…' : 'Включаю…',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          ),
          const SizedBox(height: 16),
          if (_error != null) Text(_error!, style: const TextStyle(color: Pal.red)),
          Box(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Имя этого телефона: ${_rx.name}', style: const TextStyle(fontWeight: FontWeight.w800)),
                if (_ip.isNotEmpty) Text('Адрес: $_ip', style: const TextStyle(color: Pal.muted)),
                const SizedBox(height: 10),
                const Text(
                  'Как это работает:\n'
                  '1. Оба телефона в одной Wi-Fi сети.\n'
                  '2. На другом телефоне: Пульт → «📡 Wi-Fi» — там появится этот телефон.\n'
                  '3. Не закрывай этот экран — сюда будут приходить пуки, картинки, вибрация и фонарик 😄\n\n'
                  'Двойное нажатие по прикол-экрану — убрать его.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          WideBtn(
            text: 'Поменять имя',
            emoji: '✏️',
            onTap: () async {
              final n = await askText(context, 'Имя телефона', 'Например: Телефон Димы');
              if (n != null) setState(() => _rx.name = n);
            },
          ),
        ],
      ),
    );
  }
}
