import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_layer.dart';

Future<Uint8List> _render(String arabic, {String? translation}) =>
    renderAyahLayerPng(
      width: 1080,
      height: 2340,
      arabic: arabic,
      reference: '2:255',
      translation: translation,
      color: Colors.white,
    );

void main() {
  testWidgets('renders a transparent PNG of the screen size', (tester) async {
    await tester.runAsync(() async {
      final png = await _render('one', translation: 'text');
      expect(png.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
      final dims = ByteData.sublistView(png, 16, 24);
      expect(dims.getUint32(0), 1080);
      expect(dims.getUint32(4), 2340);
      final codec = await ui.instantiateImageCodec(png);
      final frame = await codec.getNextFrame();
      final px = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      expect(px!.getUint8(3), 0);
    });
  });

  testWidgets('a long ayah shrinks to fit', (tester) async {
    await tester.runAsync(() async {
      final png = await _render('word ' * 40, translation: 'text ' * 30);
      expect(png.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    });
  });

  testWidgets('an ayah that cannot fit throws instead of being cut', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await expectLater(_render('word ' * 3000), throwsA(isA<StateError>()));
    });
  });
}
