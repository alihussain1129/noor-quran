import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'wallpaper_renderer.dart';

/// A transparent screen-sized image with the text of one wallpaper: the
/// translation as the main text, the Arabic only when it is given, and small
/// lines for the reference, the grade and the credit.
///
/// Nothing is ever shortened or reworded. If everything cannot fit legibly
/// this throws, so a cut-off ayah or hadith is never shown.
Future<Uint8List> renderContentLayerPng({
  required int width,
  required int height,
  String? arabic,
  bool arabicIsQuran = true,
  String? translation,
  bool urdu = false,
  required String reference,
  bool referenceIsArabic = false,
  String? note,
  String? credit,
  required Color color,
  bool shadow = true,
  double shadowStrength = 0.6,
}) async {
  final ar = arabic;
  final hasArabic = ar != null && ar.trim().isNotEmpty;
  final tr = translation?.trim();
  final hasTranslation = tr != null && tr.isNotEmpty;
  final nt = note?.trim();
  final cr = credit?.trim();
  if (!hasArabic && !hasTranslation) {
    throw ArgumentError('There is no text to draw.');
  }
  if (hasArabic && arabicIsQuran) await ensureWallpaperFont();

  final w = width.toDouble();
  final h = height.toDouble();
  final k = w / 360;
  final band = Rect.fromLTRB(28 * k, h * 0.34, w - 28 * k, h * 0.70);
  final textWidth = band.width;
  final shadows = shadow
      ? <Shadow>[
          Shadow(
            color: Colors.black.withValues(alpha: shadowStrength.clamp(0, 1)),
            blurRadius: 6 * k,
            offset: Offset(0, 2 * k),
          ),
        ]
      : const <Shadow>[];

  TextPainter layout(String text, TextStyle style, TextDirection dir) =>
      TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: dir,
        textAlign: TextAlign.center,
      )..layout(minWidth: textWidth, maxWidth: textWidth);

  List<TextPainter>? attempt(double scale) {
    final both = hasArabic && hasTranslation;
    final parts = <TextPainter>[];
    if (hasArabic) {
      parts.add(
        layout(
          ar,
          TextStyle(
            fontFamily: arabicIsQuran ? wallpaperFontFamily : 'NotoNaskhArabic',
            fontFamilyFallback: arabicIsQuran ? const <String>[] : null,
            fontSize: (both ? 22 : 26) * k * scale,
            height: 2.0,
            color: color,
            shadows: shadows,
          ),
          TextDirection.rtl,
        ),
      );
    }
    if (hasTranslation) {
      final base = urdu ? (hasArabic ? 16.0 : 20.0) : (hasArabic ? 14.0 : 18.0);
      parts.add(
        layout(
          tr,
          TextStyle(
            fontFamily: urdu ? 'NotoNastaliqUrdu' : 'Manrope',
            fontSize: base * k * scale,
            height: urdu ? 2.0 : 1.5,
            color: color.withValues(alpha: 0.95),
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
          fontFamily: referenceIsArabic ? 'NotoNaskhArabic' : 'Manrope',
          fontSize: 13 * k * scale,
          fontWeight: FontWeight.w700,
          height: referenceIsArabic ? 1.8 : null,
          color: color.withValues(alpha: 0.85),
          shadows: shadows,
        ),
        referenceIsArabic ? TextDirection.rtl : TextDirection.ltr,
      ),
    );
    if (nt != null && nt.isNotEmpty) {
      parts.add(
        layout(
          nt,
          TextStyle(
            fontFamily: urdu ? 'NotoNastaliqUrdu' : 'Manrope',
            fontSize: 11 * k * scale,
            height: urdu ? 2.0 : 1.4,
            color: color.withValues(alpha: 0.8),
            shadows: shadows,
          ),
          urdu ? TextDirection.rtl : TextDirection.ltr,
        ),
      );
    }
    if (cr != null && cr.isNotEmpty) {
      parts.add(
        layout(
          cr,
          TextStyle(
            fontFamily: 'Manrope',
            fontSize: 10 * k * scale,
            color: color.withValues(alpha: 0.7),
            shadows: shadows,
          ),
          TextDirection.ltr,
        ),
      );
    }
    final total =
        parts.fold<double>(0, (s, p) => s + p.height) +
        (parts.length - 1) * 10 * k;
    return total <= band.height ? parts : null;
  }

  List<TextPainter>? parts;
  for (var s = 1.0; s >= 0.45 && parts == null; s -= 0.05) {
    parts = attempt(s);
  }
  if (parts == null) {
    throw StateError('The text does not fit the wallpaper.');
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
    throw StateError('Could not encode the text layer.');
  }
  return data.buffer.asUint8List();
}
