import 'package:flutter/material.dart';

import '../../app/theme/noor_reader_palette.dart';
import 'noor_backdrop.dart';

const _arabicDisplayFamily = 'NotoNaskhArabic';

/// Decorative header: crescent, geometric pattern and a mosque skyline,
/// all drawn in code.
class NoorSkylineHeader extends StatelessWidget {
  const NoorSkylineHeader({
    super.key,
    required this.palette,
    required this.title,
    required this.arabicTitle,
    required this.subtitle,
    this.caption,
    this.trailing,
    this.clock,
    this.compact = false,
  });
  final NoorReaderPalette palette;
  final String title;
  final String arabicTitle;
  final String subtitle;
  final String? caption;
  final Widget? trailing;
  final Widget? clock;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final top = MediaQuery.paddingOf(context).top;
    final headerHeight = compact ? 256.0 : 310.0;
    final skylineHeight = compact ? 126.0 : 150.0;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [p.bgTop, p.makkiBg],
          ),
          border: Border(
            bottom: BorderSide(color: p.accent.withValues(alpha: 0.6)),
          ),
        ),
        child: SizedBox(
          height: headerHeight + top,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: NoorPatternPainter(
                    color: p.accent.withValues(alpha: 0.08),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: skylineHeight,
                child: CustomPaint(painter: _SkylinePainter(fill: p.bgBottom)),
              ),
              Positioned(
                left: 28,
                top: top + (compact ? 48 : 70),
                child: CustomPaint(
                  size: const Size(44, 44),
                  painter: _CrescentPainter(color: p.accent),
                ),
              ),
              if (trailing != null)
                Positioned(right: 8, top: top + (compact ? 2 : 4), child: trailing!),
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    top + (compact ? 26 : 44),
                    16,
                    compact ? 78 : 100,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          arabicTitle,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontFamily: _arabicDisplayFamily,
                            fontSize: compact ? 44 : 52,
                            height: 1.3,
                            color: p.accent,
                          ),
                        ),
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: compact ? 27 : 30,
                            fontWeight: FontWeight.w700,
                            color: p.text,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: TextStyle(color: p.accentText, fontSize: 13),
                        ),
                        ?clock,
                        if (caption != null)
                          Text(
                            caption!,
                            style: TextStyle(color: p.muted, fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CrescentPainter extends CustomPainter {
  const _CrescentPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      Path()..addOval(
        Rect.fromCircle(
          center: c + Offset(r * 0.45, -r * 0.2),
          radius: r * 0.85,
        ),
      ),
    );
    canvas.drawPath(moon, Paint()..color = color.withValues(alpha: 0.9));
  }

  @override
  bool shouldRepaint(_CrescentPainter old) => old.color != color;
}

class _SkylinePainter extends CustomPainter {
  const _SkylinePainter({required this.fill});
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()..color = fill;

    void minaret(double cx, double width, double top) {
      final cap = width * 1.6;
      canvas.drawRect(
        Rect.fromLTRB(cx - width / 2, top + cap, cx + width / 2, h),
        paint,
      );
      canvas.drawPath(
        Path()
          ..moveTo(cx - width * 0.7, top + cap)
          ..lineTo(cx, top)
          ..lineTo(cx + width * 0.7, top + cap)
          ..close(),
        paint,
      );
      canvas.drawRect(
        Rect.fromLTRB(
          cx - width * 0.8,
          top + cap * 1.8,
          cx + width * 0.8,
          top + cap * 1.8 + 3,
        ),
        paint,
      );
    }

    void dome(double cx, double r, double baseY) {
      canvas.drawPath(
        Path()
          ..moveTo(cx - r, baseY)
          ..arcToPoint(Offset(cx + r, baseY), radius: Radius.circular(r))
          ..close(),
        paint,
      );
      canvas.drawRect(
        Rect.fromLTRB(cx - 1, baseY - r - 12, cx + 1, baseY - r + 2),
        paint,
      );
    }

    canvas.drawRect(Rect.fromLTRB(0, h * 0.88, w, h), paint);
    canvas.drawRect(Rect.fromLTRB(w * 0.2, h * 0.72, w * 0.8, h), paint);
    canvas.drawRect(Rect.fromLTRB(w * 0.34, h * 0.55, w * 0.66, h), paint);
    dome(w * 0.5, w * 0.1, h * 0.55);
    dome(w * 0.27, w * 0.045, h * 0.72);
    dome(w * 0.73, w * 0.045, h * 0.72);
    minaret(w * 0.18, 9, h * 0.08);
    minaret(w * 0.82, 9, h * 0.08);
    minaret(w * 0.07, 7, h * 0.36);
    minaret(w * 0.93, 7, h * 0.36);
  }

  @override
  bool shouldRepaint(_SkylinePainter old) => old.fill != fill;
}
