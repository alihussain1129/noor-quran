import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/noor_reader_palette.dart';

/// Eight-pointed star lattice, drawn very faintly behind decorative screens.
class NoorPatternPainter extends CustomPainter {
  const NoorPatternPainter({required this.color, this.cell = 56});
  final Color color;
  final double cell;

  Path _star(Offset c, double r) {
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final rad = i.isEven ? r : r * 0.72;
      final a = -math.pi / 2 + i * math.pi / 8;
      final pt = Offset(c.dx + math.cos(a) * rad, c.dy + math.sin(a) * rad);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = color;
    final r = cell * 0.36;
    var row = 0;
    for (var y = 0.0; y < size.height + cell; y += cell) {
      final shift = row.isOdd ? cell / 2 : 0.0;
      for (var x = -cell; x < size.width + cell; x += cell) {
        canvas.drawPath(_star(Offset(x + shift, y), r), paint);
      }
      row++;
    }
  }

  @override
  bool shouldRepaint(NoorPatternPainter old) =>
      old.color != color || old.cell != cell;
}

/// Emerald gradient with a faint geometric pattern.
class NoorBackdrop extends StatelessWidget {
  const NoorBackdrop({super.key, required this.palette, required this.child});
  final NoorReaderPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.bgTop, palette.bgBottom],
        ),
      ),
      child: CustomPaint(
        painter: NoorPatternPainter(
          color: palette.accent.withValues(alpha: 0.07),
        ),
        child: child,
      ),
    );
  }
}
