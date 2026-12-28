import 'dart:typed_data';
import 'dart:ui' as ui;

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
