// Поиск приколов по названию (одинаково на обоих телефонах).
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../screen/animations.dart';
import '../screen/pictures.dart';
import '../screen/sounds.dart';

SoundFx? soundById(String id) {
  for (final s in [...fartFx, ...soundFx]) {
    if (s.title == id) return s;
  }
  return null;
}

AnimFx? animById(String id) {
  for (final a in animations) {
    if (a.title == id) return a;
  }
  return null;
}

Future<Uint8List>? pictureById(String id) {
  for (final p in [...specialPics, ...morePics]) {
    if (p.title == id) return p.make();
  }
  for (final p in pranks) {
    if (p.text == id) return renderCard(p);
  }
  return null;
}

Future<Uint8List> textCard(String text) => renderCard(Prank('', text, const Color(0xFF311B92)));
