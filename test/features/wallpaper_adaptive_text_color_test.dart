import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_image_renderer.dart';

Future<Uint8List> _solidWallpaper(Color color) async {
  const width = 360;
  const height = 780;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));
  canvas.drawColor(color, BlendMode.src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  testWidgets('bright wallpaper area automatically selects dark text', (tester) async {
    await tester.runAsync(() async {
      final png = await _solidWallpaper(Colors.white);
      final color = await adaptiveWallpaperTextColor(png, width: 360, height: 780);
      expect(color.computeLuminance(), lessThan(0.1));
    });
  });

  testWidgets('dark wallpaper area automatically selects light text', (tester) async {
    await tester.runAsync(() async {
      final png = await _solidWallpaper(const Color(0xFF101820));
      final color = await adaptiveWallpaperTextColor(png, width: 360, height: 780);
      expect(color.computeLuminance(), greaterThan(0.9));
    });
  });

  testWidgets('black overlay is included when sampling the final wallpaper', (tester) async {
    await tester.runAsync(() async {
      final png = await _solidWallpaper(Colors.white);
      final color = await adaptiveWallpaperTextColor(
        png,
        width: 360,
        height: 780,
        blackOverlayOpacity: 0.8,
      );
      expect(color.computeLuminance(), greaterThan(0.9));
    });
  });

  test('gradient backgrounds include the live wallpaper dark overlay', () {
    final color = adaptiveWallpaperTextColorForColor(
      Colors.white,
      blackOverlayOpacity: 0.8,
    );
    expect(color.computeLuminance(), greaterThan(0.9));
  });

  test('gradient backgrounds choose dark text on light colours', () {
    final color = adaptiveWallpaperTextColorForColor(const Color(0xFFF5E8CF));
    expect(color.computeLuminance(), lessThan(0.1));
  });

  test('gradient backgrounds choose light text on dark colours', () {
    final color = adaptiveWallpaperTextColorForColor(const Color(0xFF101820));
    expect(color.computeLuminance(), greaterThan(0.9));
  });

  test('dark foreground gets a light halo on dark mixed-image regions', () {
    expect(
      adaptiveWallpaperShadowColor(const Color(0xFF171A18)),
      Colors.white,
    );
  });

  test('light foreground gets a dark halo on bright mixed-image regions', () {
    expect(
      adaptiveWallpaperShadowColor(const Color(0xFFFDFCF7)),
      Colors.black,
    );
  });
}
