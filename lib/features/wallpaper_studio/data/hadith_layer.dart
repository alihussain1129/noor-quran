import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'wallpaper_image_renderer.dart';
import 'wallpaper_typography.dart';

const hadithArabicFont = 'NotoNaskhArabic';
const hadithUrduFont = 'NotoNastaliqUrdu';
const hadithEnglishFont = 'Manrope';

const _metaFallback = <String>[hadithArabicFont, hadithUrduFont];

class HadithLayerException implements Exception {
  const HadithLayerException(this.message);
  final String message;
  @override
  String toString() => 'HadithLayerException: $message';
}

/// A transparent screen-sized image holding one hadith, for the live
/// wallpaper to draw. Text is drawn exactly as given. If everything
/// requested cannot fit at a readable size this throws; it never drops,
/// shortens or crops anything.
Future<Uint8List> renderHadithLayerPng({
  required int width,
  required int height,
  String? arabic,
  String? translation,
  bool urdu = false,
  required String reference,
  WallpaperTextStyle referenceStyle = const WallpaperTextStyle(),
  Color? arabicColor,
  Color? translationColor,
  String grade = '',
  String attribution = '',
  required Color color,
  bool shadow = true,
  double shadowStrength = 0.6,
  Uint8List? backgroundPng,
  double backgroundOverlayOpacity = 0,
  bool adaptTextColor = true,
}) async {
  if (width <= 0 || height <= 0) {
    throw const HadithLayerException('The screen size is not valid.');
  }
  final ar = (arabic != null && arabic.trim().isNotEmpty) ? arabic : null;
  final tr = (translation != null && translation.trim().isNotEmpty)
      ? translation
      : null;
  if (ar == null && tr == null) {
    throw const HadithLayerException('There is no hadith text to draw.');
  }
  if (reference.trim().isEmpty) {
    throw const HadithLayerException('A reference is required.');
  }
  // Translated hadith keep the strict rule. Arabic-only text from a source
  // that gives no grade or attribution draws without those lines.
  if (tr != null && (grade.trim().isEmpty || attribution.trim().isEmpty)) {
    throw const HadithLayerException(
      'Reference, grade and attribution are all required.',
    );
  }

  final w = width.toDouble();
  final h = height.toDouble();
  final k = w / 360;
  final band = Rect.fromLTRB(24 * k, h * 0.36, w - 24 * k, h * 0.74);
  final textWidth = band.width;
  final gap = 8 * k;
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

  TextPainter layout(String text, TextStyle style, TextDirection dir) =>
      TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: dir,
        textAlign: TextAlign.center,
      )..layout(minWidth: textWidth, maxWidth: textWidth);

  double totalOf(List<TextPainter> p) =>
      p.fold<double>(0, (s, e) => s + e.height) + (p.length - 1) * gap;

  TextStyle meta(double size, double scale, FontWeight weight, double alpha) =>
      TextStyle(
        fontFamily: referenceStyle.androidFamily,
        fontFamilyFallback: _metaFallback,
        fontSize: size * k * math.max(scale, 0.85) * referenceStyle.scale,
        fontWeight: referenceStyle.bold ? FontWeight.bold : weight,
        fontStyle: referenceStyle.italic ? FontStyle.italic : FontStyle.normal,
        letterSpacing: referenceStyle.letterSpacing * k,
        height: 1.5,
        color: (referenceStyle.color == null ? color : Color(referenceStyle.color!)).withValues(alpha: alpha),
        shadows: shadows,
      );

  List<TextPainter> build(double scale) {
    final parts = <TextPainter>[];
    if (ar != null) {
      parts.add(
        layout(
          ar,
          TextStyle(
            fontFamily: hadithArabicFont,
            fontFamilyFallback: const <String>[],
            fontSize: 20 * k * scale,
            height: 1.9,
            color: arabicColor ?? color,
            shadows: shadows,
          ),
          TextDirection.rtl,
        ),
      );
    }
    if (tr != null) {
      parts.add(
        layout(
          tr,
          TextStyle(
            fontFamily: urdu ? hadithUrduFont : hadithEnglishFont,
            fontSize: (urdu ? 15 : 13) * k * scale,
            height: urdu ? 2.0 : 1.5,
            color: (translationColor ?? color).withValues(alpha: 0.92),
            shadows: shadows,
          ),
          urdu ? TextDirection.rtl : TextDirection.ltr,
        ),
      );
    }
    parts.add(
      layout(
        reference,
        meta(13, scale, FontWeight.w700, 0.85),
        TextDirection.ltr,
      ),
    );
    if (grade.trim().isNotEmpty) {
      parts.add(
        layout(
          grade,
          meta(11, scale, FontWeight.w500, 0.75),
          TextDirection.ltr,
        ),
      );
    }
    if (attribution.trim().isNotEmpty) {
      parts.add(
        layout(
          attribution,
          meta(11, scale, FontWeight.w500, 0.75),
          TextDirection.ltr,
        ),
      );
    }
    return parts;
  }

  List<TextPainter>? chosen;
  for (var i = 0; i <= 6 && chosen == null; i++) {
    final parts = build(1.0 - i * 0.05);
    if (totalOf(parts) <= band.height) {
      chosen = parts;
    } else {
      for (final p in parts) {
        p.dispose();
      }
    }
  }
  if (chosen == null) {
    throw const HadithLayerException(
      'The hadith does not fit the wallpaper at a readable size.',
    );
  }

  try {
    var sampleY = band.top + (band.height - totalOf(chosen)) / 2;
    if (adaptTextColor && backgroundPng != null) {
      var painterIndex = 0;
      for (final painter in chosen) {
        final hasExplicitColor = (ar != null && painterIndex == 0 && arabicColor != null) ||
            (tr != null && painterIndex == (ar == null ? 0 : 1) && translationColor != null) ||
            (painterIndex >= (ar == null ? 0 : 1) + (tr == null ? 0 : 1) && referenceStyle.color != null);
        painterIndex++;
        final span = painter.text;
        if (!hasExplicitColor && span is TextSpan && span.text != null && span.style != null) {
          final localColor = await adaptiveWallpaperTextColor(
            backgroundPng,
            width: width,
            height: height,
            blackOverlayOpacity: backgroundOverlayOpacity,
            sampleRegion: Rect.fromLTRB(
              band.left / w,
              sampleY / h,
              band.right / w,
              (sampleY + painter.height) / h,
            ),
          );
          final originalStyle = span.style!;
          final alpha = originalStyle.color?.a ?? 1.0;
          final localShadows = originalStyle.shadows
              ?.map((shadow) => Shadow(
                    color: adaptiveWallpaperShadowColor(localColor)
                        .withValues(alpha: shadow.color.a),
                    blurRadius: shadow.blurRadius,
                    offset: shadow.offset,
                  ))
              .toList(growable: false);
          painter.text = TextSpan(
            text: span.text,
            style: originalStyle.copyWith(
              color: localColor.withValues(alpha: alpha),
              shadows: localShadows,
            ),
          );
          painter.layout(minWidth: textWidth, maxWidth: textWidth);
        }
        sampleY += painter.height + gap;
      }
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, w, h));
    var y = band.top + (band.height - totalOf(chosen)) / 2;
    for (final p in chosen) {
      p.paint(canvas, Offset(band.left, y));
      y += p.height + gap;
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    if (data == null) {
      throw const HadithLayerException('Could not encode the hadith layer.');
    }
    return data.buffer.asUint8List();
  } finally {
    for (final p in chosen) {
      p.dispose();
    }
  }
}
