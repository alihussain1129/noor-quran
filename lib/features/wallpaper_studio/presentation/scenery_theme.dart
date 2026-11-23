import 'dart:math' as math;

import 'package:flutter/material.dart';

enum SceneStyle { hills, dunes, pines, waves }

enum SceneBody { moon, sun, none }

/// Everything needed to draw one scene from a background's own colours.
class SceneTheme {
  const SceneTheme(
    this.label,
    this.top,
    this.bottom,
    this.accent,
    this.style,
    this.body, {
    this.bodyX = 0.78,
    this.bodyY = 0.2,
    this.light = false,
  });

  final String label;
  final Color top;
  final Color bottom;
  final Color accent;
  final SceneStyle style;
  final SceneBody body;
  final double bodyX;
  final double bodyY;

  /// Light backgrounds get pale ridges and no stars, so dark text stays clear.
  final bool light;
}

double _wave(double x, double phase, double freq, double rough) =>
    0.55 * math.sin(x * math.pi * 2.2 * freq + phase) +
    rough * 0.30 * math.sin(x * math.pi * 5.1 * freq + phase * 2) +
    rough * 0.15 * math.sin(x * math.pi * 11 * freq + phase * 3);

void _ridge(
  Canvas c,
  Size s, {
  required double base,
  required double amp,
  required double phase,
  required double freq,
  required double rough,
  required Color color,
}) {
  final path = Path()..moveTo(0, s.height);
  const steps = 64;
  for (var i = 0; i <= steps; i++) {
    final t = i / steps;
    path.lineTo(
      s.width * t,
      s.height * base - amp * s.height * _wave(t, phase, freq, rough),
    );
  }
  path
    ..lineTo(s.width, s.height)
    ..close();
  c.drawPath(path, Paint()..color = color);
}

Color _shade(SceneTheme t, double k) =>
    Color.lerp(t.bottom, Colors.black, (t.light ? 0.2 : 0.55) * k)!;

void _layers(
  Canvas c,
  Size s,
  SceneTheme t,
  List<double> bases,
  List<double> amps, {
  required double freq,
  required double rough,
}) {
  final n = bases.length;
  for (var i = 0; i < n; i++) {
    final k = 0.35 + 0.65 * (n == 1 ? 1.0 : i / (n - 1));
    _ridge(
      c,
      s,
      base: bases[i],
      amp: amps[i],
      phase: 0.6 + i * 1.7,
      freq: freq,
      rough: rough,
      color: _shade(t, k),
    );
  }
}

void _pines(
  Canvas c,
  Size s,
  SceneTheme t,
  double base,
  double amp,
  double phase,
) {
  final paint = Paint()..color = _shade(t, 1);
  final r = math.Random(11);
  final tw = s.width * 0.04;
  final th = s.height * 0.07;
  var x = 0.0;
  while (x < s.width) {
    final h = th * (0.7 + r.nextDouble() * 0.7);
    final y =
        s.height * base - amp * s.height * _wave(x / s.width, phase, 1, 0.4);
    final tree = Path()
      ..moveTo(x, y + 2)
      ..lineTo(x + tw / 2, y - h)
      ..lineTo(x + tw, y + 2)
      ..close();
    c.drawPath(tree, paint);
    x += tw * (0.55 + r.nextDouble() * 0.5);
  }
}

void _stars(Canvas c, Size s, int seed) {
  final r = math.Random(seed);
  final p = Paint();
  for (var i = 0; i < 70; i++) {
    final x = r.nextDouble() * s.width;
    final y = r.nextDouble() * s.height * 0.55;
    p.color = Colors.white.withValues(alpha: 0.3 + r.nextDouble() * 0.6);
    c.drawCircle(Offset(x, y), 0.8 + r.nextDouble() * 1.6, p);
  }
}

void _body(Canvas c, Size s, SceneTheme t) {
  final sun = t.body == SceneBody.sun;
  final color = Color.lerp(t.accent, Colors.white, t.light ? 0.45 : 0.12)!;
  final o = Offset(s.width * t.bodyX, s.height * t.bodyY);
  final radius = s.width * (sun ? 0.085 : 0.07);
  final glow = Paint()
    ..color = color.withValues(alpha: sun ? 0.4 : 0.26)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.9);
  c.drawCircle(o, radius * (sun ? 2.4 : 1.8), glow);
  c.drawCircle(o, radius, Paint()..color = color);
}

/// Draws a complete scene: sky gradient, stars, moon or sun, layered ridges.
void paintSceneTheme(Canvas c, Size s, SceneTheme t) {
  final rect = Offset.zero & s;
  final mid = Color.lerp(t.top, t.bottom, 0.55)!;
  final horizon = Color.lerp(t.bottom, t.accent, t.light ? 0.12 : 0.28)!;
  c.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [t.top, mid, horizon],
        stops: const [0.0, 0.6, 1.0],
      ).createShader(rect),
  );
  if (!t.light && t.body == SceneBody.moon) {
    _stars(c, s, t.label.length * 31 + 7);
  }
  if (t.body != SceneBody.none) {
    _body(c, s, t);
  }
  switch (t.style) {
    case SceneStyle.hills:
      _layers(
        c,
        s,
        t,
        const [0.70, 0.78, 0.87],
        const [0.07, 0.06, 0.05],
        freq: 1,
        rough: 1,
      );
    case SceneStyle.dunes:
      _layers(
        c,
        s,
        t,
        const [0.74, 0.82, 0.90],
        const [0.05, 0.045, 0.04],
        freq: 0.7,
        rough: 0.25,
      );
    case SceneStyle.pines:
      _layers(
        c,
        s,
        t,
        const [0.72, 0.84],
        const [0.05, 0.04],
        freq: 1,
        rough: 0.4,
      );
      _pines(c, s, t, 0.84, 0.04, 0.6 + 1.7);
    case SceneStyle.waves:
      _layers(
        c,
        s,
        t,
        const [0.62, 0.72, 0.82, 0.92],
        const [0.012, 0.014, 0.016, 0.018],
        freq: 3,
        rough: 0.15,
      );
  }
}
