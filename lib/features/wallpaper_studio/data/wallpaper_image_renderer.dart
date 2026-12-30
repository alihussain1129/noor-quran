import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Decodes a user-selected image and centre-crops it to fill the portrait
/// wallpaper canvas without stretching. The returned PNG is embedded in the
/// validated wallpaper generation, so Android never needs gallery access.
Future<Uint8List> renderWallpaperImagePng(Uint8List bytes, {
  required int width, required int height,
}) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  try {
    final sourceAspect = image.width / image.height;
    final targetAspect = width / height;
    late final ui.Rect src;
    if (sourceAspect > targetAspect) {
      final cropWidth = image.height * targetAspect;
      src = ui.Rect.fromLTWH((image.width - cropWidth) / 2, 0, cropWidth, image.height.toDouble());
    } else {
      final cropHeight = image.width / targetAspect;
      src = ui.Rect.fromLTWH(0, (image.height - cropHeight) / 2, image.width.toDouble(), cropHeight);
    }
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder, ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));
    canvas.drawImageRect(image, src, ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.high);
    final picture = recorder.endRecording();
    final output = await picture.toImage(width, height);
    try {
      final data = await output.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not encode wallpaper image.');
      return data.buffer.asUint8List();
    } finally {
      output.dispose();
      picture.dispose();
    }
  } finally {
    image.dispose();
    codec.dispose();
  }
}


/// Renders a wallpaper and derives its text colour from the same decoded
/// output image. This avoids encoding to PNG and decoding that PNG again just
/// to inspect its pixels during automatic schedule generation.
Future<({Uint8List png, Color textColor})> renderWallpaperImageWithTextColor(
  Uint8List bytes, {
  required int width,
  required int height,
  double blackOverlayOpacity = 0,
  Rect? sampleRegion,
}) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  try {
    final sourceAspect = image.width / image.height;
    final targetAspect = width / height;
    late final ui.Rect src;
    if (sourceAspect > targetAspect) {
      final cropWidth = image.height * targetAspect;
      src = ui.Rect.fromLTWH(
        (image.width - cropWidth) / 2, 0, cropWidth, image.height.toDouble(),
      );
    } else {
      final cropHeight = image.width / targetAspect;
      src = ui.Rect.fromLTWH(
        0, (image.height - cropHeight) / 2, image.width.toDouble(), cropHeight,
      );
    }
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    );
    canvas.drawImageRect(
      image,
      src,
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );
    final picture = recorder.endRecording();
    final output = await picture.toImage(width, height);
    try {
      final pngData = await output.toByteData(format: ui.ImageByteFormat.png);
      final pixelData = await output.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (pngData == null || pixelData == null) {
        throw StateError('Could not prepare wallpaper image.');
      }
      final rgba = pixelData.buffer.asUint8List(
        pixelData.offsetInBytes,
        pixelData.lengthInBytes,
      );
      return (
        png: pngData.buffer.asUint8List(
          pngData.offsetInBytes,
          pngData.lengthInBytes,
        ),
        textColor: _adaptiveWallpaperTextColorFromRgba(
          rgba,
          width: width,
          height: height,
          blackOverlayOpacity: blackOverlayOpacity,
          sampleRegion: sampleRegion,
        ),
      );
    } finally {
      output.dispose();
      picture.dispose();
    }
  } finally {
    image.dispose();
    codec.dispose();
  }
}

/// Chooses a high-contrast foreground from the actual pixels behind the
/// Quran text area. White is used on darker scenes; near-black on bright
/// skies, marble and sunlit photographs.
Future<Color> adaptiveWallpaperTextColor(
  Uint8List png, {
  required int width,
  required int height,
  double blackOverlayOpacity = 0,
  Rect? sampleRegion,
}) async {
  final codec = await ui.instantiateImageCodec(
    png,
    targetWidth: width,
    targetHeight: height,
  );
  try {
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) throw StateError('Could not sample wallpaper pixels.');
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      return _adaptiveWallpaperTextColorFromRgba(
        bytes,
        width: width,
        height: height,
        blackOverlayOpacity: blackOverlayOpacity,
        sampleRegion: sampleRegion,
      );
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

Color _adaptiveWallpaperTextColorFromRgba(
  Uint8List bytes, {
  required int width,
  required int height,
  double blackOverlayOpacity = 0,
  Rect? sampleRegion,
}) {
  final region = sampleRegion ?? const Rect.fromLTRB(0.08, 0.34, 0.92, 0.74);
  final left = region.left.clamp(0.0, 1.0).toDouble();
  final top = region.top.clamp(0.0, 1.0).toDouble();
  final right = region.right.clamp(left + 0.001, 1.0).toDouble();
  final bottom = region.bottom.clamp(top + 0.001, 1.0).toDouble();
  final x0 = (width * left).round().clamp(0, width - 1).toInt();
  final x1 = (width * right).round().clamp(x0 + 1, width).toInt();
  final y0 = (height * top).round().clamp(0, height - 1).toInt();
  final y1 = (height * bottom).round().clamp(y0 + 1, height).toInt();
  final stepX = ((x1 - x0) / 24).ceil().clamp(1, width).toInt();
  final stepY = ((y1 - y0) / 8).ceil().clamp(1, height).toInt();
  final luminances = <double>[];
  final overlay = blackOverlayOpacity.clamp(0.0, 0.8).toDouble();
  for (var y = y0; y < y1; y += stepY) {
    for (var x = x0; x < x1; x += stepX) {
      final offset = (y * width + x) * 4;
      final alpha = bytes[offset + 3] / 255.0;
      final r = bytes[offset] / 255.0 * alpha * (1 - overlay);
      final g = bytes[offset + 1] / 255.0 * alpha * (1 - overlay);
      final b = bytes[offset + 2] / 255.0 * alpha * (1 - overlay);
      double linear(double value) => value <= 0.04045
          ? value / 12.92
          : ((value + 0.055) / 1.055) * ((value + 0.055) / 1.055);
      luminances.add(
        0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b),
      );
    }
  }
  luminances.sort();
  double percentile(double fraction) {
    if (luminances.isEmpty) return 0.5;
    final index = ((luminances.length - 1) * fraction).round();
    return luminances[index];
  }

  double contrast(double foreground, double background) {
    final lighter = foreground > background ? foreground : background;
    final darker = foreground > background ? background : foreground;
    return (lighter + 0.05) / (darker + 0.05);
  }

  const darkText = Color(0xFF171A18);
  const lightText = Color(0xFFFDFCF7);
  final darkWorstCase = contrast(
    darkText.computeLuminance(),
    percentile(0.25),
  );
  final lightWorstCase = contrast(
    lightText.computeLuminance(),
    percentile(0.75),
  );
  return darkWorstCase >= lightWorstCase ? darkText : lightText;
}

/// A soft opposite-colour halo keeps glyph edges visible on mixed photographs.
Color adaptiveWallpaperShadowColor(Color foreground) =>
    foreground.computeLuminance() < 0.5 ? Colors.white : Colors.black;

/// Contrast choice for gradient backgrounds that are represented by two
/// colours instead of a pre-rendered image.
Color adaptiveWallpaperTextColorForColor(
  Color background, {
  double blackOverlayOpacity = 0,
}) {
  final overlay = blackOverlayOpacity.clamp(0.0, 0.8).toDouble();
  final composited = Color.alphaBlend(
    Colors.black.withValues(alpha: overlay),
    background,
  );
  final luminance = composited.computeLuminance();
  final whiteContrast = 1.05 / (luminance + 0.05);
  final darkContrast = (luminance + 0.05) / 0.05;
  return darkContrast >= whiteContrast
      ? const Color(0xFF171A18)
      : const Color(0xFFFDFCF7);
}
