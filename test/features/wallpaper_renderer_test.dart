import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_renderer.dart';

WallpaperSpec _spec(String arabic, {int w = 360, int h = 780}) => WallpaperSpec(
  width: w,
  height: h,
  top: const Color(0xFF000000),
  bottom: const Color(0xFF222222),
  text: const Color(0xFFFFFFFF),
  accent: const Color(0xFFD4AF37),
  arabic: arabic,
  reference: '1:1',
);

void _expectPng(Uint8List b, int w, int h) {
  expect(b.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
  final dims = ByteData.sublistView(b, 16, 24);
  expect(dims.getUint32(0), w);
  expect(dims.getUint32(4), h);
}

void main() {
  testWidgets('renders a PNG of the requested size', (tester) async {
    final png = await tester.runAsync(() => renderWallpaperPng(_spec('one')));
    _expectPng(png!, 360, 780);
  });

  testWidgets('renders the Arabic ayah with its Urdu translation', (
    tester,
  ) async {
    final png = await tester.runAsync(
      () => renderWallpaperPng(
        WallpaperSpec(
          width: 720,
          height: 1560,
          top: const Color(0xFF000000),
          bottom: const Color(0xFF222222),
          text: const Color(0xFFFFFFFF),
          accent: const Color(0xFFD4AF37),
          arabic: 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
          reference: '1:1',
          translation: 'شروع اللہ کے نام سے جو نہایت مہربان رحم کرنے والا ہے',
          urdu: true,
        ),
      ),
    );
    _expectPng(png!, 720, 1560);
  });

  testWidgets('renders a translation-only wallpaper when Arabic is hidden', (
    tester,
  ) async {
    final png = await tester.runAsync(
      () => renderWallpaperPng(
        WallpaperSpec(
          width: 720,
          height: 1560,
          top: const Color(0xFF000000),
          bottom: const Color(0xFF222222),
          text: const Color(0xFFFFFFFF),
          accent: const Color(0xFFD4AF37),
          arabic: '',
          reference: '2:185',
          translation: 'The month of Ramadan is that in which the Quran was revealed.',
        ),
      ),
    );
    _expectPng(png!, 720, 1560);
  });

  testWidgets('a very long text still renders at a larger size', (
    tester,
  ) async {
    final png = await tester.runAsync(
      () => renderWallpaperPng(_spec('word ' * 400, w: 1080, h: 2340)),
    );
    _expectPng(png!, 1080, 2340);
  });
}
