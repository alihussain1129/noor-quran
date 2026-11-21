import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/noor_reader_palette.dart';

/// Eight-pointed star badge with an inner ring and the ayah number.
/// Drawn in code, so there are no image assets and no licence questions.
class AyahBadge extends StatelessWidget {
  const AyahBadge({
    super.key,
    required this.number,
    required this.palette,
    this.size = 34,
  });

  final int number;
  final NoorReaderPalette palette;
  final double size;

  @override
  Widget build(BuildContext context) {
    final digits = '$number'.length;
    final fontScale = digits >= 3 ? 0.30 : (digits == 2 ? 0.36 : 0.42);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BadgePainter(
          line: palette.accent,
          fill: palette.accent.withValues(alpha: 0.12),
        ),
        child: Center(
          child: Text(
            '$number',
            style: TextStyle(
              fontSize: size * fontScale,
              fontWeight: FontWeight.w700,
              color: palette.parchmentText,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}

class _BadgePainter extends CustomPainter {
  const _BadgePainter({required this.line, required this.fill});
  final Color line;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = size.shortestSide / 2 - 1;
    final inner = outer * 0.80;
    const points = 8;

    final star = Path();
    for (var i = 0; i < points * 2; i++) {
      final r = i.isEven ? outer : inner;
      final a = -math.pi / 2 + i * math.pi / points;
      final pt = Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r);
      if (i == 0) {
        star.moveTo(pt.dx, pt.dy);
      } else {
        star.lineTo(pt.dx, pt.dy);
      }
    }
    star.close();

    canvas.drawPath(star, Paint()..color = fill);
    canvas.drawPath(
      star,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeJoin = StrokeJoin.round
        ..color = line,
    );
    canvas.drawCircle(
      c,
      outer * 0.66,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = line.withValues(alpha: 0.7),
    );
  }

  @override
  bool shouldRepaint(_BadgePainter old) => old.line != line || old.fill != fill;
}
