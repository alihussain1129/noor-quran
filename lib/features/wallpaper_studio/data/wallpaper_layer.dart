import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'wallpaper_renderer.dart';
import 'wallpaper_image_renderer.dart';

/// A transparent screen-sized image holding only the ayah, its translation
/// and its reference, for the live wallpaper to draw over its background.
/// The Arabic is drawn exactly as given, in the Quran font. If everything
/// cannot fit legibly this throws, so a cut-off ayah is never shown.
Future<Uint8List> renderAyahLayerPng({
  required int width,
  required int height,
  required String arabic,
  required String reference,
  String? translation,
  bool urdu = false,
  required Color color,
  bool shadow = true,
  double shadowStrength = 0.6,
}) async {
  await ensureWallpaperFont();

  final w = width.toDouble();
  final h = height.toDouble();
  final k = w / 360;
  final band = Rect.fromLTRB(28 * k, h * 0.40, w - 28 * k, h * 0.68);
  final textWidth = band.width;
  final halo = adaptiveWallpaperShadowColor(color);
  final shadows = shadow
      ? <Shadow>[
          Shadow(
            color: halo.withValues(alpha: shadowStrength.clamp(0, 1)),
            blurRadius: 6 * k,
            offset: Offset(0, 2 * k),
          ),
        ]
      : const <Shadow>[];
  final tr = translation?.trim();

  TextPainter layout(String text, TextStyle style, TextDirection dir) =>
      TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: dir,
        textAlign: TextAlign.center,
      )..layout(minWidth: textWidth, maxWidth: textWidth);

  List<TextPainter>? attempt(double scale, bool withTranslation) {
    final parts = <TextPainter>[
      layout(
        arabic,
        TextStyle(
          fontFamily: wallpaperFontFamily,
          fontFamilyFallback: const <String>[],
          fontSize: 26 * k * scale,
          height: 2.0,
          color: color,
          shadows: shadows,
        ),
        TextDirection.rtl,
      ),
    ];
    if (withTranslation && tr != null && tr.isNotEmpty) {
      parts.add(
        layout(
          tr,
          TextStyle(
            fontFamily: urdu ? 'NotoNastaliqUrdu' : 'Manrope',
            fontSize: (urdu ? 15 : 13) * k * scale,
            height: urdu ? 2.0 : 1.5,
            color: color.withValues(alpha: 0.9),
            shadows: shadows,
          ),
          urdu ? TextDirection.rtl : TextDirection.ltr,
        ),
      );
    }
    parts.add(
      layout(
        reference,
        TextStyle(
          fontFamily: 'Manrope',
          fontSize: 14 * k,
          fontWeight: FontWeight.w700,
          color: color.withValues(alpha: 0.8),
          shadows: shadows,
        ),
        TextDirection.ltr,
      ),
    );
    final total =
        parts.fold<double>(0, (s, p) => s + p.height) +
        (parts.length - 1) * 10 * k;
    return total <= band.height ? parts : null;
  }

  List<TextPainter>? parts;
  for (var s = 1.0; s >= 0.6 && parts == null; s -= 0.05) {
    parts = attempt(s, true);
  }
  for (var s = 1.0; s >= 0.4 && parts == null; s -= 0.05) {
    parts = attempt(s, false);
  }
  if (parts == null) {
    throw StateError('The ayah does not fit the wallpaper.');
  }

  final total =
      parts.fold<double>(0, (s, p) => s + p.height) +
      (parts.length - 1) * 10 * k;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, w, h));
  var y = band.top + (band.height - total) / 2;
  for (final p in parts) {
    p.paint(canvas, Offset(band.left, y));
    y += p.height + 10 * k;
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  if (data == null) {
    throw StateError('Could not encode the ayah layer.');
  }
  return data.buffer.asUint8List();
}
