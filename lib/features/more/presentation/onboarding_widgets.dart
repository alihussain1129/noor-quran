import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Ivory, emerald and antique gold, with a dark variant for dark theme.
class OnbColors {
  const OnbColors._(this.dark);
  factory OnbColors.of(BuildContext context) =>
      OnbColors._(Theme.of(context).brightness == Brightness.dark);

  final bool dark;

  static const emerald = Color(0xFF125352);
  static const emeraldLight = Color(0xFF247C72);
  static const gold = Color(0xFFC9A24B);
  static const goldLight = Color(0xFFE6C77A);

  Color get bg => dark ? const Color(0xFF0E1C1B) : const Color(0xFFFBF5E6);
  Color get card => dark ? const Color(0xFF16302F) : const Color(0xFFFFFBF1);
  Color get text => dark ? const Color(0xFFF1E9D2) : const Color(0xFF1C2B2A);
  Color get muted => dark ? const Color(0xFFB9B29C) : const Color(0xFF5E6B69);
  Color get accent => dark ? const Color(0xFF7CC4B8) : emerald;
}

/// The existing Noor mark: gold lettering on emerald.
class NoorLogoMark extends StatelessWidget {
  const NoorLogoMark({super.key, this.size = 88});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [OnbColors.emerald, OnbColors.emeraldLight],
        ),
        borderRadius: BorderRadius.circular(size * .3),
        border: Border.all(color: OnbColors.gold, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .2),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Text(
        'نور',
        style: TextStyle(
          color: OnbColors.goldLight,
          fontSize: size * .47,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Soft rounded card with a thin gold edge.
class OnbCard extends StatelessWidget {
  const OnbCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = OnbColors.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: OnbColors.gold.withValues(alpha: .35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.dark ? .25 : .06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Arch-shaped emerald header with a faint star lattice, and the logo over
/// its point. Fades in briefly; no delay to the content.
class OnboardingHeader extends StatelessWidget {
  const OnboardingHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final c = OnbColors.of(context);
    final top = MediaQuery.paddingOf(context).top;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(opacity: t, child: child),
      child: SizedBox(
        height: 190 + top,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Positioned.fill(
              bottom: 40,
              child: CustomPaint(
                painter: _ArchPainter(
                  fill: c.dark ? const Color(0xFF123F3D) : OnbColors.emerald,
                ),
              ),
            ),
            const Positioned(bottom: 0, child: NoorLogoMark()),
          ],
        ),
      ),
    );
  }
}

class _ArchPainter extends CustomPainter {
  _ArchPainter({required this.fill});
  final Color fill;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;
    final arch = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * .55)
      ..quadraticBezierTo(w * .86, h * .72, w * .5, h)
      ..quadraticBezierTo(w * .14, h * .72, 0, h * .55)
      ..close();
    canvas.drawPath(arch, Paint()..color = fill);

    canvas.save();
    canvas.clipPath(arch);
    final line = Paint()
      ..color = OnbColors.goldLight.withValues(alpha: .22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const step = 34.0;
    for (var y = 0.0; y < h + step; y += step) {
      for (var x = 0.0; x < w + step; x += step) {
        _star(canvas, Offset(x, y), 11, line);
      }
    }
    canvas.restore();

    canvas.drawPath(
      arch,
      Paint()
        ..color = OnbColors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _star(Canvas canvas, Offset c, double r, Paint paint) {
    for (var k = 0; k < 2; k++) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final a = k * math.pi / 4 + math.pi / 4 + i * math.pi / 2;
        final p = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_ArchPainter old) => old.fill != fill;
}

/// Shared layout: scrolling content under the arch, fixed step dots and
/// buttons at the bottom so they are never pushed off small screens.
class OnboardingFrame extends StatelessWidget {
  const OnboardingFrame({
    super.key,
    required this.step,
    required this.children,
    required this.actions,
  });

  final int step;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = OnbColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const OnboardingHeader(),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: children,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 6, 24, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < 4; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: i == step ? 22 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: i == step
                                    ? OnbColors.gold
                                    : OnbColors.gold.withValues(alpha: .35),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ...actions,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Primary emerald button used on all three screens.
class OnbPrimaryButton extends StatelessWidget {
  const OnbPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: OnbColors.emerald,
        foregroundColor: const Color(0xFFFBF5E6),
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: OnbColors.gold, width: 1.5),
        ),
      ),
      child: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
    );
  }
}

TextStyle onbHeading(BuildContext context) => TextStyle(
  fontFamily: 'serif',
  fontSize: 28,
  fontWeight: FontWeight.w800,
  color: OnbColors.of(context).text,
);
