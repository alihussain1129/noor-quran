import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../presentation/scenery_painter.dart';
import 'wallpaper_image_renderer.dart';

/// Draws a wallpaper straight onto a canvas, with no widgets, so it also works
/// in a background isolate. The Quran font is loaded here under its own family
/// name. If it cannot be loaded this throws: a wallpaper must never be made
/// with a silently substituted font.
const wallpaperFontFamily = 'NoorWallpaperUthmani';
const _fontAsset = 'assets/fonts/KFGQPC-UthmanicHafs-V22.ttf';

class WallpaperSpec {
  const WallpaperSpec({
    required this.width,
    required this.height,
    required this.top,
    required this.bottom,
    required this.text,
    required this.accent,
    required this.arabic,
    required this.reference,
    this.translation,
    this.urdu = false,
    this.scenery,
  });

  final int width;
  final int height;
  final Color top;
  final Color bottom;
  final Color text;
  final Color accent;
  final String arabic;
  final String reference;
  final String? translation;
  final bool urdu;
  final SceneryKind? scenery;
}

Future<void>? _fontLoad;

Future<void> _loadFont() async {
  final loader = FontLoader(wallpaperFontFamily)
    ..addFont(rootBundle.load(_fontAsset));
  await loader.load();
}

Future<void> ensureWallpaperFont() async {
  final pending = _fontLoad ??= _loadFont();
  try {
    await pending;
  } catch (_) {
    _fontLoad = null;
    rethrow;
  }
}


Future<Color> _adaptiveTextColorForSpec(WallpaperSpec s) async {
  final w = s.width.toDouble();
  final h = s.height.toDouble();
  final k = w / 360;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, w, h));

  if (s.scenery != null) {
    SceneryPainter(s.scenery!).paint(canvas, Size(w, h));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, h),
          [
            Colors.black.withValues(alpha: 0.12),
            Colors.transparent,
            Colors.black.withValues(alpha: 0.34),
          ],
          const [0, 0.46, 1],
        ),
    );
    final frame = Rect.fromLTRB(28 * k, 28 * k, w - 28 * k, h - 28 * k);
    final rounded = RRect.fromRectAndRadius(frame, Radius.circular(24 * k));
    canvas.drawRRect(
      rounded,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(frame.left, frame.top),
          Offset(frame.left, frame.bottom),
          [
            Colors.black.withValues(alpha: 0.30),
            Colors.black.withValues(alpha: 0.48),
            Colors.black.withValues(alpha: 0.36),
          ],
          const [0, 0.58, 1],
        ),
    );
  } else {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, h),
          [s.top, s.bottom],
        ),
    );
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(s.width, s.height);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('Could not sample wallpaper background.');
    return await adaptiveWallpaperTextColor(
      data.buffer.asUint8List(),
      width: s.width,
      height: s.height,
    );
  } finally {
    image.dispose();
    picture.dispose();
  }
}

Future<Uint8List> renderWallpaperPng(WallpaperSpec s) async {
  await ensureWallpaperFont();
  // WallpaperSpec.text is the effective colour selected by the caller. It is
  // already adaptive in intelligent mode and user-selected in custom mode.
  // Recomputing it here silently discarded custom colours for Ayat/translation.
  final adaptiveText = s.text;
  final textShadow = adaptiveText.computeLuminance() > 0.5
      ? Colors.black.withValues(alpha: 0.48)
      : Colors.white.withValues(alpha: 0.38);

  final w = s.width.toDouble();
  final h = s.height.toDouble();
  final k = w / 360; // all sizes are designed at 360 wide
  final full = Rect.fromLTWH(0, 0, w, h);

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, full);

  if (s.scenery != null) {
    SceneryPainter(s.scenery!).paint(canvas, Size(w, h));
  } else {
    canvas.drawRect(
      full,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), [
          s.top,
          s.bottom,
        ]),
    );
  }

  // A restrained edge vignette keeps the scenery visible while helping
  // light Quranic text remain readable over bright skies and architecture.
  if (s.scenery != null) {
    canvas.drawRect(
      full,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, 0),
          Offset(0, h),
          [
            Colors.black.withValues(alpha: 0.12),
            Colors.transparent,
            Colors.black.withValues(alpha: 0.34),
          ],
          const [0, 0.46, 1],
        ),
    );
  }

  final frame = Rect.fromLTRB(28 * k, 28 * k, w - 28 * k, h - 28 * k);
  final frameRRect = RRect.fromRectAndRadius(frame, Radius.circular(24 * k));
  if (s.scenery != null) {
    canvas.drawRRect(
      frameRRect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(frame.left, frame.top),
          Offset(frame.left, frame.bottom),
          [
            Colors.black.withValues(alpha: 0.30),
            Colors.black.withValues(alpha: 0.48),
            Colors.black.withValues(alpha: 0.36),
          ],
          const [0, 0.58, 1],
        ),
    );
    canvas.drawRRect(
      frameRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75 * k
        ..color = Colors.white.withValues(alpha: 0.20),
    );
  }
  canvas.drawRRect(
    frameRRect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * k
      ..color = s.accent.withValues(alpha: 0.78),
  );

  final textWidth = frame.width - 2 * 28 * k;
  final left = frame.left + 28 * k;
  final topInner = frame.top + 48 * k;
  final bottomInner = frame.bottom - 48 * k;

  final ref = TextPainter(
    text: TextSpan(
      text: s.reference,
      style: TextStyle(
        color: adaptiveText,
        fontSize: 20 * k,
        fontWeight: FontWeight.w700,
        shadows: [
          Shadow(
            color: textShadow,
            blurRadius: 5 * k,
            offset: Offset(0, 1 * k),
          ),
        ],
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(minWidth: textWidth, maxWidth: textWidth);
  final refTop = bottomInner - ref.height;

  final availHeight = refTop - topInner - 12 * k;
  final hasArabic = s.arabic.trim().isNotEmpty;
  final translationText = s.translation?.trim();
  final hasTranslation =
      translationText != null && translationText.isNotEmpty;
  TextPainter arabic(double size) => TextPainter(
    text: TextSpan(
      text: s.arabic,
      style: TextStyle(
        fontFamily: wallpaperFontFamily,
        fontFamilyFallback: const <String>[],
        fontSize: size,
        height: 1.75,
        color: adaptiveText,
        shadows: [
          Shadow(
            color: textShadow,
            blurRadius: 7 * k,
            offset: Offset(0, 2 * k),
          ),
        ],
      ),
    ),
    textDirection: TextDirection.rtl,
    textAlign: TextAlign.center,
  )..layout(minWidth: textWidth, maxWidth: textWidth);
  TextPainter translation(double size) => TextPainter(
    text: TextSpan(
      text: translationText,
      style: TextStyle(
        fontFamily: s.urdu ? 'NotoNastaliqUrdu' : 'Manrope',
        fontSize: size,
        height: s.urdu ? 2.0 : 1.5,
        color: adaptiveText.withValues(alpha: 0.96),
        shadows: [
          Shadow(
            color: textShadow,
            blurRadius: 6 * k,
            offset: Offset(0, 1 * k),
          ),
        ],
      ),
    ),
    textDirection: s.urdu ? TextDirection.rtl : TextDirection.ltr,
    textAlign: TextAlign.center,
  )..layout(minWidth: textWidth, maxWidth: textWidth);

  // Reserve space for both Arabic and its translation. Keep both complete;
  // reduce their type scale together instead of clipping one of the texts.
  final safeAvailHeight = availHeight > 1 * k ? availHeight : 1 * k;
  final arabicBase = hasTranslation && hasArabic ? 22 * k : 30 * k;
  final translationBase = hasArabic
      ? (s.urdu ? 16.0 : 14.0) * k
      : (s.urdu ? 20.0 : 18.0) * k;
  final minimumScale = hasTranslation ? 0.55 : 8 / 30;
  var scale = 1.0;
  TextPainter? arabicPainter = hasArabic ? arabic(arabicBase) : null;
  var translationPainter = hasTranslation
      ? translation(translationBase)
      : null;
  double contentHeight() =>
      (arabicPainter?.height ?? 0) +
      (arabicPainter != null && translationPainter != null ? 8 * k : 0) +
      (translationPainter?.height ?? 0);
  while (contentHeight() > safeAvailHeight && scale > minimumScale) {
    scale = (scale - 0.025).clamp(minimumScale, 1.0).toDouble();
    arabicPainter = hasArabic ? arabic(arabicBase * scale) : null;
    translationPainter = hasTranslation
        ? translation(translationBase * scale)
        : null;
  }

  // Keep the full Quranic text and translation; center the group when it fits
  // and anchor it to the top of its reserved area on unusually long passages.
  final groupHeight = contentHeight();
  final textTop = groupHeight <= safeAvailHeight
      ? topInner + (safeAvailHeight - groupHeight) / 2
      : topInner;
  arabicPainter?.paint(canvas, Offset(left, textTop));
  final translationTop =
      textTop +
      (arabicPainter?.height ?? 0) +
      (arabicPainter != null && translationPainter != null ? 8 * k : 0);
  translationPainter?.paint(canvas, Offset(left, translationTop));
  ref.paint(canvas, Offset(left, refTop));

  final picture = recorder.endRecording();
  final image = await picture.toImage(s.width, s.height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  if (data == null) {
    throw StateError('Could not encode the wallpaper image.');
  }
  return data.buffer.asUint8List();
}
