import 'dart:math' as math;

import 'package:flutter/material.dart';

enum WallpaperSceneStyle { hills, dunes, pines, waves, umbrellaCourtyard, lanternStillLife, mosqueArch, camelSilhouette, windowMosque, courtyardColumns, mosqueWaterfront, quranStillLife, floralMosqueArch, kaabaCourtyard, nabawiDome, geometricTilework, lanternCourtyard }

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
  final WallpaperSceneStyle style;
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
    case WallpaperSceneStyle.hills:
      _layers(
        c,
        s,
        t,
        const [0.70, 0.78, 0.87],
        const [0.07, 0.06, 0.05],
        freq: 1,
        rough: 1,
      );
    case WallpaperSceneStyle.dunes:
      _layers(
        c,
        s,
        t,
        const [0.74, 0.82, 0.90],
        const [0.05, 0.045, 0.04],
        freq: 0.7,
        rough: 0.25,
      );
    case WallpaperSceneStyle.pines:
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
    case WallpaperSceneStyle.waves:
      _layers(
        c,
        s,
        t,
        const [0.62, 0.72, 0.82, 0.92],
        const [0.012, 0.014, 0.016, 0.018],
        freq: 3,
        rough: 0.15,
      );

    case WallpaperSceneStyle.umbrellaCourtyard:
      _layers(c, s, t, const [0.74, 0.86], const [0.02, 0.015], freq: 0.5, rough: 0.2);
      for (var i = 0; i < 4; i++) {
        final x = s.width * (0.12 + i * 0.25);
        final y = s.height * (0.25 + (i % 2) * 0.06);
        final r = s.width * 0.19;
        final canopy = Path()..moveTo(x-r,y+r*0.2)..quadraticBezierTo(x,y-r*0.75,x+r,y+r*0.2)..close();
        c.drawPath(canopy, Paint()..color = Color.lerp(t.top,t.accent,0.45)!);
        c.drawPath(canopy, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = t.accent);
        c.drawLine(Offset(x,y+r*0.15),Offset(x,s.height*0.78),Paint()..color = Color.lerp(t.top,Colors.black,0.55)!..strokeWidth = s.width*0.025);
      }
      c.drawRect(Rect.fromLTWH(0,s.height*0.78,s.width,s.height*0.22),Paint()..color=Color.lerp(t.bottom,Colors.black,0.3)!);
    case WallpaperSceneStyle.lanternStillLife:
      c.drawRect(Rect.fromLTWH(0,s.height*0.72,s.width,s.height*0.28),Paint()..color=Color.lerp(t.bottom,Colors.black,0.45)!);
      final glow = Paint()..color=t.accent.withValues(alpha:0.4)..maskFilter=MaskFilter.blur(BlurStyle.normal,s.width*0.12);
      c.drawCircle(Offset(s.width*0.5,s.height*0.58),s.width*0.16,glow);
      final lantern=Path()..moveTo(s.width*0.39,s.height*0.37)..lineTo(s.width*0.61,s.height*0.37)..lineTo(s.width*0.65,s.height*0.68)..lineTo(s.width*0.5,s.height*0.73)..lineTo(s.width*0.35,s.height*0.68)..close();
      c.drawPath(lantern,Paint()..color=Color.lerp(t.top,Colors.black,0.4)!);
      c.drawPath(lantern,Paint()..style=PaintingStyle.stroke..strokeWidth=4..color=t.accent);
      c.drawRect(Rect.fromLTWH(s.width*0.43,s.height*0.45,s.width*0.14,s.height*0.16),Paint()..color=t.accent.withValues(alpha:0.75));
      c.drawLine(Offset(s.width*0.5,s.height*0.24),Offset(s.width*0.5,s.height*0.37),Paint()..color=t.accent..strokeWidth=3);
    case WallpaperSceneStyle.mosqueArch:
      final arch=Path()..moveTo(s.width*0.1,s.height)..lineTo(s.width*0.1,s.height*0.35)..cubicTo(s.width*0.1,s.height*0.02,s.width*0.9,s.height*0.02,s.width*0.9,s.height*0.35)..lineTo(s.width*0.9,s.height)..close();
      c.drawPath(arch,Paint()..color=Color.lerp(t.bottom,Colors.black,0.5)!);
      final inner=Path()..moveTo(s.width*0.28,s.height)..lineTo(s.width*0.28,s.height*0.42)..cubicTo(s.width*0.28,s.height*0.18,s.width*0.72,s.height*0.18,s.width*0.72,s.height*0.42)..lineTo(s.width*0.72,s.height)..close();
      c.drawPath(inner,Paint()..shader=LinearGradient(colors:[t.accent,t.bottom]).createShader(rect));
      c.drawPath(arch,Paint()..style=PaintingStyle.stroke..strokeWidth=s.width*0.035..color=t.accent);
    case WallpaperSceneStyle.camelSilhouette:
      final ground=s.height*0.78;
      final dark=Paint()..color=const Color(0xFF17151A);
      c.drawRect(Rect.fromLTWH(0,ground,s.width,s.height-ground),dark);
      c.drawOval(Rect.fromCenter(center:Offset(s.width*0.43,ground*0.87),width:s.width*0.45,height:s.height*0.13),dark);
      c.drawLine(Offset(s.width*0.58,ground*0.82),Offset(s.width*0.68,ground*0.52),Paint()..color=dark.color..strokeWidth=s.width*0.05..strokeCap=StrokeCap.round);
      c.drawCircle(Offset(s.width*0.7,ground*0.51),s.width*0.035,dark);
      for(final x in [0.28,0.4,0.53,0.61]) { c.drawLine(Offset(s.width*x,ground*0.9),Offset(s.width*(x-0.02),s.height*0.97),Paint()..color=dark.color..strokeWidth=s.width*0.025); }
      c.drawCircle(Offset(s.width*0.83,ground*0.7),s.width*0.025,dark);
      c.drawLine(Offset(s.width*0.83,ground*0.74),Offset(s.width*0.83,s.height*0.96),Paint()..color=dark.color..strokeWidth=s.width*0.03);
    case WallpaperSceneStyle.windowMosque:
      final sky=Rect.fromLTWH(s.width*0.12,s.height*0.12,s.width*0.76,s.height*0.62);
      c.drawRect(sky,Paint()..shader=LinearGradient(colors:[t.top,t.accent,t.bottom]).createShader(sky));
      c.drawCircle(Offset(s.width*0.52,s.height*0.48),s.width*0.13,Paint()..color=t.accent);
      final dark=Paint()..color=const Color(0xFF121A2A);
      for(var i=0;i<4;i++){final x=s.width*(0.18+i*0.18);c.drawRect(Rect.fromLTWH(x,s.height*0.64,s.width*0.08,s.height*0.1),dark);c.drawArc(Rect.fromLTWH(x,s.height*0.57,s.width*0.08,s.height*0.14),math.pi,math.pi,false,dark);}
      final frame=Paint()..color=Color.lerp(t.top,Colors.black,0.7)!;
      c.drawRect(Rect.fromLTWH(0,0,s.width*0.12,s.height),frame);c.drawRect(Rect.fromLTWH(s.width*0.88,0,s.width*0.12,s.height),frame);c.drawRect(Rect.fromLTWH(0,0,s.width,s.height*0.12),frame);c.drawRect(Rect.fromLTWH(0,s.height*0.74,s.width,s.height*0.26),frame);
    case WallpaperSceneStyle.mosqueWaterfront:
      final horizon = s.height * 0.72;
      final water = Rect.fromLTWH(0, horizon, s.width, s.height - horizon);
      c.drawRect(
        water,
        Paint()
          ..shader = LinearGradient(
            colors: [t.bottom, Color.lerp(t.top, Colors.black, 0.45)!],
          ).createShader(water),
      );
      final silhouette = Paint()..color = const Color(0xFF101522);
      final base = horizon;
      c.drawRect(
        Rect.fromLTRB(s.width * 0.24, base - s.height * 0.13,
            s.width * 0.76, base),
        silhouette,
      );
      for (final item in [
        (0.50, 0.16),
        (0.34, 0.10),
        (0.66, 0.10),
      ]) {
        final x = s.width * item.$1;
        final radius = s.width * item.$2;
        final y = base - s.height * 0.13;
        final dome = Path()
          ..moveTo(x - radius, y)
          ..quadraticBezierTo(x, y - radius * 1.8, x + radius, y)
          ..close();
        c.drawPath(dome, silhouette);
      }
      for (final fraction in [0.18, 0.82]) {
        final x = s.width * fraction;
        final top = base - s.height * 0.34;
        final width = s.width * 0.025;
        c.drawRect(
          Rect.fromLTRB(x - width, top, x + width, base),
          silhouette,
        );
        final spire = Path()
          ..moveTo(x - width * 1.7, top)
          ..lineTo(x, top - s.height * 0.07)
          ..lineTo(x + width * 1.7, top)
          ..close();
        c.drawPath(spire, silhouette);
      }
      for (var i = 0; i < 18; i++) {
        final y = base + s.height * (0.025 + i * 0.012);
        c.drawLine(
          Offset(s.width * 0.34, y),
          Offset(s.width * 0.66, y),
          Paint()
            ..color = t.accent.withValues(alpha: 0.18)
            ..strokeWidth = 2 + i.toDouble(),
        );
      }
    case WallpaperSceneStyle.quranStillLife:
      final table = s.height * 0.73;
      c.drawRect(
        Rect.fromLTWH(0, table, s.width, s.height - table),
        Paint()..color = Color.lerp(t.bottom, Colors.black, 0.55)!,
      );
      final glow = Paint()
        ..color = t.accent.withValues(alpha: 0.24)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.width * 0.16);
      c.drawCircle(Offset(s.width * 0.76, s.height * 0.45),
          s.width * 0.17, glow);
      final book = Path()
        ..moveTo(s.width * 0.18, table - s.height * 0.11)
        ..lineTo(s.width * 0.48, table - s.height * 0.20)
        ..lineTo(s.width * 0.78, table - s.height * 0.11)
        ..lineTo(s.width * 0.48, table - s.height * 0.02)
        ..close();
      c.drawPath(book, Paint()..color = const Color(0xFF183C36));
      c.drawPath(
        book,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = t.accent,
      );
      c.drawLine(
        Offset(s.width * 0.48, table - s.height * 0.20),
        Offset(s.width * 0.48, table - s.height * 0.02),
        Paint()..color = t.accent..strokeWidth = 3,
      );
      for (var i = 0; i < 4; i++) {
        c.drawLine(
          Offset(s.width * (0.27 + i * 0.035),
              table - s.height * (0.12 - i * 0.008)),
          Offset(s.width * (0.45 + i * 0.01),
              table - s.height * (0.17 - i * 0.006)),
          Paint()..color = t.accent.withValues(alpha: 0.65)..strokeWidth = 2,
        );
      }
      final lantern = Rect.fromCenter(
        center: Offset(s.width * 0.78, s.height * 0.55),
        width: s.width * 0.16,
        height: s.height * 0.18,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(lantern, Radius.circular(s.width * 0.025)),
        Paint()..color = Color.lerp(t.top, Colors.black, 0.3)!,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(lantern, Radius.circular(s.width * 0.025)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = t.accent,
      );
      c.drawCircle(lantern.center, s.width * 0.035,
          Paint()..color = t.accent);
    case WallpaperSceneStyle.floralMosqueArch:
      final outerArch = Path()
        ..moveTo(s.width * 0.08, s.height)
        ..lineTo(s.width * 0.08, s.height * 0.34)
        ..cubicTo(s.width * 0.08, s.height * 0.02,
            s.width * 0.92, s.height * 0.02, s.width * 0.92,
            s.height * 0.34)
        ..lineTo(s.width * 0.92, s.height)
        ..close();
      c.drawPath(
        outerArch,
        Paint()..color = Color.lerp(t.top, Colors.black, 0.45)!,
      );
      final opening = Path()
        ..moveTo(s.width * 0.23, s.height)
        ..lineTo(s.width * 0.23, s.height * 0.42)
        ..quadraticBezierTo(s.width * 0.5, s.height * 0.05,
            s.width * 0.77, s.height * 0.42)
        ..lineTo(s.width * 0.77, s.height)
        ..close();
      c.drawPath(
        opening,
        Paint()
          ..shader = LinearGradient(
            colors: [t.top, t.bottom, t.accent],
          ).createShader(rect),
      );
      c.drawPath(
        outerArch,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s.width * 0.025
          ..color = t.accent,
      );
      final flowerPaint = Paint()..color = t.accent.withValues(alpha: 0.8);
      for (var i = 0; i < 14; i++) {
        final x = s.width * (0.12 + (i % 7) * 0.13);
        final y = s.height * (0.68 + (i % 2) * 0.08);
        c.drawCircle(Offset(x, y), s.width * 0.012, flowerPaint);
      }
    case WallpaperSceneStyle.courtyardColumns:
      final floor=s.height*0.78;
      c.drawRect(Rect.fromLTWH(0,floor,s.width,s.height-floor),Paint()..color=Color.lerp(t.bottom,Colors.black,0.3)!);
      for(var i=0;i<5;i++){final x=s.width*(0.08+i*0.22);final top=s.height*(0.16+(i%2)*0.07);final w=s.width*0.075;c.drawRect(Rect.fromLTWH(x,top,w,floor-top),Paint()..color=Color.lerp(t.top,Colors.black,0.5)!);c.drawRect(Rect.fromLTWH(x-w*0.2,top,w*1.4,w*0.4),Paint()..color=t.accent);c.drawRect(Rect.fromLTWH(x-w*0.2,floor-w*0.25,w*1.4,w*0.25),Paint()..color=t.accent.withValues(alpha:0.7));}
      for(var i=0;i<8;i++){final y=floor+i*s.height*0.025;c.drawLine(Offset(0,y),Offset(s.width,y),Paint()..color=t.accent.withValues(alpha:0.12)..strokeWidth=1);}
    case WallpaperSceneStyle.geometricTilework:
      final arch = Path()..moveTo(s.width*0.08,s.height)..lineTo(s.width*0.08,s.height*0.34)..quadraticBezierTo(s.width*0.5,s.height*-0.04,s.width*0.92,s.height*0.34)..lineTo(s.width*0.92,s.height)..close();
      c.drawPath(arch,Paint()..color=Color.lerp(t.top,Colors.black,0.35)!);
      final opening = Path()..moveTo(s.width*0.2,s.height)..lineTo(s.width*0.2,s.height*0.4)..quadraticBezierTo(s.width*0.5,s.height*0.12,s.width*0.8,s.height*0.4)..lineTo(s.width*0.8,s.height)..close();
      c.drawPath(opening,Paint()..shader=LinearGradient(colors:[t.top,t.bottom,t.accent]).createShader(rect));
      c.drawPath(arch,Paint()..style=PaintingStyle.stroke..strokeWidth=s.width*0.035..color=t.accent);
      for(var row=0;row<7;row++){
        for(var col=0;col<5;col++){
          final x=s.width*(0.22+col*0.14);
          final y=s.height*(0.48+row*0.065);
          final d=s.width*0.035;
          final tile=Path()..moveTo(x,y-d)..lineTo(x+d,y)..lineTo(x,y+d)..lineTo(x-d,y)..close();
          c.drawPath(tile,Paint()..style=PaintingStyle.stroke..strokeWidth=1.5..color=t.accent.withValues(alpha:0.72));
          c.drawCircle(Offset(x,y),d*0.22,Paint()..color=t.accent.withValues(alpha:0.8));
        }
      }
    case WallpaperSceneStyle.lanternCourtyard:
      c.drawRect(Rect.fromLTWH(0,s.height*0.78,s.width,s.height*0.22),Paint()..color=Color.lerp(t.bottom,Colors.black,0.38)!);
      for(final item in [(0.24,0.48),(0.5,0.36),(0.76,0.5)]){
        final x=s.width*item.$1, top=s.height*item.$2, w=s.width*0.13, h=s.height*0.22;
        final glow=Paint()..color=t.accent.withValues(alpha:0.22)..maskFilter=MaskFilter.blur(BlurStyle.normal,s.width*0.07);
        c.drawCircle(Offset(x,top+h*0.52),s.width*0.1,glow);
        final body=Rect.fromLTWH(x-w/2,top,w,h);
        c.drawRRect(RRect.fromRectAndRadius(body,Radius.circular(s.width*0.018)),Paint()..color=Color.lerp(t.top,Colors.black,0.32)!);
        c.drawRRect(RRect.fromRectAndRadius(body,Radius.circular(s.width*0.018)),Paint()..style=PaintingStyle.stroke..strokeWidth=2.5..color=t.accent);
        c.drawRect(Rect.fromLTWH(x-w*0.28,top+h*0.24,w*0.56,h*0.5),Paint()..color=t.accent.withValues(alpha:0.72));
        c.drawLine(Offset(x,top-s.height*0.09),Offset(x,top),Paint()..color=t.accent..strokeWidth=2);
        c.drawLine(Offset(x-w*0.24,top-s.height*0.09),Offset(x+w*0.24,top-s.height*0.09),Paint()..color=t.accent..strokeWidth=2);
      }
    case WallpaperSceneStyle.kaabaCourtyard:
      final floor = s.height * 0.68;
      c.drawRect(Rect.fromLTWH(0, floor, s.width, s.height - floor),
        Paint()..shader = LinearGradient(colors: [Color.lerp(t.bottom, Colors.white, 0.12)!, Color.lerp(t.bottom, Colors.black, 0.28)!]).createShader(Rect.fromLTWH(0, floor, s.width, s.height-floor)));
      for (var i = 0; i < 7; i++) {
        final y = floor + i * s.height * 0.035;
        c.drawLine(Offset(0, y), Offset(s.width, y), Paint()..color = t.accent.withValues(alpha: 0.14)..strokeWidth = 1.5);
      }
      final cube = Rect.fromLTWH(s.width * 0.31, s.height * 0.37, s.width * 0.38, s.height * 0.31);
      c.drawRect(cube, Paint()..color = const Color(0xFF101216));
      c.drawRect(Rect.fromLTWH(cube.left, cube.top + cube.height * 0.2, cube.width, cube.height * 0.075), Paint()..color = t.accent);
      c.drawRect(Rect.fromLTWH(cube.left + cube.width * 0.72, cube.top, cube.width * 0.28, cube.height), Paint()..color = const Color(0xFF24252A).withValues(alpha: 0.75));
      c.drawRect(cube, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = t.accent.withValues(alpha: 0.75));
      for (final x in [0.12, 0.88]) {
        final minaret = Rect.fromLTWH(s.width*x-s.width*0.018, s.height*0.24, s.width*0.036, s.height*0.44);
        c.drawRect(minaret, Paint()..color = const Color(0xFF172337));
        c.drawCircle(Offset(s.width*x, s.height*0.23), s.width*0.035, Paint()..color = t.accent);
        c.drawPath(Path()..moveTo(s.width*x-s.width*0.035,s.height*0.2)..lineTo(s.width*x,s.height*0.13)..lineTo(s.width*x+s.width*0.035,s.height*0.2)..close(), Paint()..color = const Color(0xFF172337));
      }
    case WallpaperSceneStyle.nabawiDome:
      final floor = s.height * 0.72;
      c.drawRect(Rect.fromLTWH(0, floor, s.width, s.height-floor), Paint()..color = Color.lerp(t.bottom, Colors.black, 0.3)!);
      final domeRect = Rect.fromLTWH(s.width*0.28, s.height*0.38, s.width*0.44, s.height*0.34);
      final dome = Path()..moveTo(domeRect.left,domeRect.bottom)..quadraticBezierTo(domeRect.center.dx,domeRect.top-s.height*0.14,domeRect.right,domeRect.bottom)..close();
      c.drawPath(dome, Paint()..color = const Color(0xFF287B55));
      c.drawPath(dome, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = t.accent);
      c.drawRect(Rect.fromLTWH(s.width*0.46,s.height*0.28,s.width*0.08,s.height*0.1), Paint()..color = t.accent);
      c.drawCircle(Offset(s.width*0.5,s.height*0.26),s.width*0.018,Paint()..color=t.accent);
      for (final x in [0.12,0.82]) {
        c.drawRect(Rect.fromLTWH(s.width*x,s.height*0.3,s.width*0.055,s.height*0.42),Paint()..color=const Color(0xFF34465A));
        c.drawCircle(Offset(s.width*(x+0.0275),s.height*0.29),s.width*0.045,Paint()..color=t.accent);
        c.drawPath(Path()..moveTo(s.width*(x-0.01),s.height*0.26)..lineTo(s.width*(x+0.0275),s.height*0.17)..lineTo(s.width*(x+0.065),s.height*0.26)..close(),Paint()..color=const Color(0xFF34465A));
      }

  }
}
