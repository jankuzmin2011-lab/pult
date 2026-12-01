// Прикол на весь экран телефона. Включи трансляцию экрана — и он будет на проекторе/телевизоре.
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../util/phone.dart';
import 'animations.dart';

class FullscreenScreen extends StatefulWidget {
  const FullscreenScreen({super.key, this.image, this.anim, this.videoPath, this.sound});

  final Uint8List? image;
  final AnimFx? anim;
  final String? videoPath;
  final Uint8List? sound; // звук, который играет по кругу

  @override
  State<FullscreenScreen> createState() => _FullscreenScreenState();
}

class _FullscreenScreenState extends State<FullscreenScreen> {
  VideoPlayerController? _video;
  AudioPlayer? _audio;
  bool _hint = true;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    Phone.keepScreenOn(true);
    final path = widget.videoPath;
    if (path != null) {
      final v = VideoPlayerController.file(File(path));
      _video = v;
      v.initialize().then((_) {
        v.setLooping(true);
        v.play();
        if (mounted) setState(() {});
      });
    }
    final snd = widget.sound;
    if (snd != null) {
      final a = AudioPlayer();
      _audio = a;
      a.setReleaseMode(ReleaseMode.loop);
      a.play(BytesSource(snd));
    }
    Future<void>.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _hint = false);
    });
  }

  @override
  void dispose() {
    _video?.dispose();
    _audio?.dispose();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    Phone.keepScreenOn(false);
    super.dispose();
  }

  Widget _content() {
    final img = widget.image;
    if (img != null) return Image.memory(img, fit: BoxFit.contain, gaplessPlayback: true);
    final a = widget.anim;
    if (a != null) return AnimView(fx: a);
    final v = _video;
    if (v != null) {
      if (!v.value.isInitialized) return const Center(child: CircularProgressIndicator());
      return Center(child: AspectRatio(aspectRatio: v.value.aspectRatio, child: VideoPlayer(v)));
    }
    return const SizedBox();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: () => Navigator.of(context).pop(),
        onTap: () => setState(() => _hint = !_hint),
        child: Stack(
          fit: StackFit.expand,
          children: [
            SizedBox.expand(child: _content()),
            if (_hint)
              Positioned(
                left: 0,
                right: 0,
                bottom: 18,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xAA000000),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text('Двойное нажатие — выйти',
                        style: TextStyle(color: Colors.white, fontSize: 14)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
