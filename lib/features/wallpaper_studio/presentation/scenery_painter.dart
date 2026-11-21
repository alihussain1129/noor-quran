import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Background scenes drawn fully in code. No images, no licences, works offline.
enum SceneryKind { sunset, night, mountains, sea, mosque }

extension SceneryKindLabel on SceneryKind {
  String get label => switch (this) {
    SceneryKind.sunset => 'Sunset',
    SceneryKind.night => 'Night sky',
    SceneryKind.mountains => 'Mountains',
    SceneryKind.sea => 'Sea',
    SceneryKind.mosque => 'Mosque',
  };
}

class SceneryPainter extends CustomPainter {
  const SceneryPainter(this.kind);

  final SceneryKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    switch (kind) {
      case SceneryKind.sunset:
        _sunset(canvas, size);
      case SceneryKind.night:
        _night(canvas, size);
      case SceneryKind.mountains:
        _mountains(canvas, size);
      case SceneryKind.sea:
        _sea(canvas, size);
      case SceneryKind.mosque:
        _mosque(canvas, size);
    }
  }

  @override
  bool shouldRepaint(SceneryPainter old) => old.kind != kind;

  // ---------- helpers ----------

  void _sky(Canvas c, Size s, List<Color> colors, [List<double>? stops]) {
    final rect = Offset.zero & s;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
        stops: stops,
      ).createShader(rect);
    c.drawRect(rect, paint);
  }

  void _stars(Canvas c, Size s, {int count = 90, double maxY = 0.6}) {
    final r = math.Random(7);
    final p = Paint();
    for (var i = 0; i < count; i++) {
      final x = r.nextDouble() * s.width;
      final y = r.nextDouble() * s.height * maxY;
      final radius = 0.8 + r.nextDouble() * 1.8;
      p.color = Colors.white.withValues(alpha: 0.35 + r.nextDouble() * 0.6);
      c.drawCircle(Offset(x, y), radius, p);
    }
  }

  void _glowCircle(Canvas c, Offset o, double radius, Color color) {
    final glow = Paint()
      ..color = color.withValues(alpha: 0.28)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.9);
    c.drawCircle(o, radius * 1.8, glow);
    c.drawCircle(o, radius, Paint()..color = color);
  }

  void _moon(Canvas c, Offset o, double radius) {
    _glowCircle(c, o, radius, const Color(0xFFF4EBD0));
    // crescent: cut a circle out of the moon with the sky colour
    final cut = Paint()..color = const Color(0xFF0B1B3A);
    c.drawCircle(o.translate(radius * 0.45, -radius * 0.1), radius * 0.92, cut);
  }

  void _ridge(
    Canvas c,
    Size s, {
    required double base,
    required double amp,
    required Color color,
    required double phase,
  }) {
    final path = Path()..moveTo(0, s.height);
    const steps = 56;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final v =
          0.55 * math.sin(t * math.pi * 2.2 + phase) +
          0.30 * math.sin(t * math.pi * 5.1 + phase * 2) +
          0.15 * math.sin(t * math.pi * 11 + phase * 3);
      path.lineTo(s.width * t, s.height * base - amp * s.height * v);
    }
    path
      ..lineTo(s.width, s.height)
      ..close();
    c.drawPath(path, Paint()..color = color);
  }

  // ---------- scenes ----------

  void _sunset(Canvas c, Size s) {
    _sky(
      c,
      s,
      const [
        Color(0xFF2B1B4D),
        Color(0xFF8E3B6B),
        Color(0xFFE8704A),
        Color(0xFFFFC46B),
      ],
      const [0.0, 0.35, 0.7, 1.0],
    );
    _glowCircle(
      c,
      Offset(s.width * 0.5, s.height * 0.62),
      s.width * 0.14,
      const Color(0xFFFFE2A0),
    );
    _ridge(
      c,
      s,
      base: 0.76,
      amp: 0.05,
      color: const Color(0xFF5A2A5A),
      phase: 0.6,
    );
    _ridge(
      c,
      s,
      base: 0.84,
      amp: 0.05,
      color: const Color(0xFF2E1740),
      phase: 2.1,
    );
    _ridge(
      c,
      s,
      base: 0.92,
      amp: 0.04,
      color: const Color(0xFF160B26),
      phase: 4.0,
    );
  }

  void _night(Canvas c, Size s) {
    _sky(c, s, const [Color(0xFF050B1F), Color(0xFF0B1B3A), Color(0xFF173A66)]);
    _stars(c, s, count: 140, maxY: 0.8);
    _moon(c, Offset(s.width * 0.72, s.height * 0.2), s.width * 0.09);
    _ridge(
      c,
      s,
      base: 0.9,
      amp: 0.03,
      color: const Color(0xFF07101F),
      phase: 1.3,
    );
  }

  void _mountains(Canvas c, Size s) {
    _sky(c, s, const [Color(0xFF1E3C72), Color(0xFF5B8FC7), Color(0xFFCFE3F2)]);
    _glowCircle(
      c,
      Offset(s.width * 0.78, s.height * 0.18),
      s.width * 0.07,
      const Color(0xFFFFF3C4),
    );
    _ridge(
      c,
      s,
      base: 0.62,
      amp: 0.10,
      color: const Color(0xFF8FA9C4),
      phase: 0.3,
    );
    _ridge(
      c,
      s,
      base: 0.72,
      amp: 0.10,
      color: const Color(0xFF5B7A99),
      phase: 1.7,
    );
    _ridge(
      c,
      s,
      base: 0.82,
      amp: 0.08,
      color: const Color(0xFF34506E),
      phase: 3.2,
    );
    _ridge(
      c,
      s,
      base: 0.92,
      amp: 0.06,
      color: const Color(0xFF1B2F46),
      phase: 5.0,
    );
  }

  void _sea(Canvas c, Size s) {
    final horizon = s.height * 0.58;
    final sky = Rect.fromLTWH(0, 0, s.width, horizon);
    c.drawRect(
      sky,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF14325C), Color(0xFFF2A65A), Color(0xFFFFD99A)],
          stops: [0.0, 0.75, 1.0],
        ).createShader(sky),
    );
    _glowCircle(
      c,
      Offset(s.width * 0.5, horizon - s.width * 0.04),
      s.width * 0.1,
      const Color(0xFFFFEBB8),
    );
    final water = Rect.fromLTRB(0, horizon, s.width, s.height);
    c.drawRect(
      water,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1F6E8C), Color(0xFF0E3B5E), Color(0xFF071F36)],
        ).createShader(water),
    );
    // light path on the water
    final glint = Paint()
      ..color = const Color(0xFFFFE9B0).withValues(alpha: 0.5);
    final r = math.Random(3);
    for (var i = 0; i < 26; i++) {
      final y = horizon + 6 + i * (s.height - horizon) / 30;
      final w = s.width * (0.04 + i * 0.012) * (0.6 + r.nextDouble() * 0.7);
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(s.width * 0.5, y),
            width: w,
            height: 3 + i * 0.12,
          ),
          const Radius.circular(3),
        ),
        glint,
      );
    }
  }

  void _mosque(Canvas c, Size s) {
    _sky(
      c,
      s,
      const [
        Color(0xFF071A2E),
        Color(0xFF0F3B52),
        Color(0xFF1F7A7A),
        Color(0xFFE9C88A),
      ],
      const [0.0, 0.45, 0.78, 1.0],
    );
    _stars(c, s, count: 70, maxY: 0.45);
    _moon(c, Offset(s.width * 0.8, s.height * 0.15), s.width * 0.06);

    final w = s.width;
    final gy = s.height * 0.8; // ground line
    final dark = Paint()..color = const Color(0xFF040C14);
    final cx = w * 0.5;

    // main hall and dome
    c.drawRect(
      Rect.fromLTRB(w * 0.28, gy - s.height * 0.07, w * 0.72, gy),
      dark,
    );
    final domeR = w * 0.17;
    final domeBase = gy - s.height * 0.07;
    c.drawPath(
      Path()
        ..moveTo(cx - domeR, domeBase)
        ..arcToPoint(
          Offset(cx + domeR, domeBase),
          radius: Radius.circular(domeR),
          clockwise: true,
        )
        ..close(),
      dark,
    );
    c.drawRect(
      Rect.fromLTWH(cx - 2, domeBase - domeR - w * 0.05, 4, w * 0.05),
      dark,
    );
    c.drawCircle(Offset(cx, domeBase - domeR - w * 0.055), 6, dark);

    // small side domes
    for (final dx in [-0.22, 0.22]) {
      final sx = cx + w * dx;
      final r = w * 0.065;
      c.drawPath(
        Path()
          ..moveTo(sx - r, domeBase)
          ..arcToPoint(
            Offset(sx + r, domeBase),
            radius: Radius.circular(r),
            clockwise: true,
          )
          ..close(),
        dark,
      );
    }

    // minarets
    for (final x in [w * 0.18, w * 0.82]) {
      final mw = w * 0.032;
      final top = gy - s.height * 0.3;
      c.drawRect(Rect.fromLTRB(x - mw, top, x + mw, gy), dark);
      c.drawRect(
        Rect.fromLTRB(x - mw * 1.8, top, x + mw * 1.8, top + s.height * 0.012),
        dark,
      );
      c.drawPath(
        Path()
          ..moveTo(x - mw * 1.3, top)
          ..lineTo(x, top - s.height * 0.07)
          ..lineTo(x + mw * 1.3, top)
          ..close(),
        dark,
      );
    }

    // ground
    c.drawRect(Rect.fromLTRB(0, gy, w, s.height), dark);
  }
}

/// Draws a scene to PNG bytes, ready to use as a wallpaper background.
Future<Uint8List> renderSceneryPng(
  SceneryKind kind, {
  int width = 1080,
  int height = 2400,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  SceneryPainter(kind).paint(canvas, Size(width.toDouble(), height.toDouble()));
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) {
    throw StateError('Could not encode scenery image');
  }
  return data.buffer.asUint8List();
}
