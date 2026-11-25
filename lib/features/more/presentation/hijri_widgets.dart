import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/design_system/noor_tokens.dart';

/// Brand colours used by the calendar and Ramadan screens.
abstract final class HijriPalette {
  static const Color deep = Color(0xFF092D2D);
  static const Color emerald = Color(0xFF125352);
  static const Color gold = Color(0xFFC6A66B);
}

/// Gold that stays readable as text: the brand gold on dark surfaces, a deeper
/// gold on light ones.
Color hijriGoldText(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? HijriPalette.gold
    : const Color(0xFF8A6A2B);

/// Dark-emerald app bar. It is dark in the light and the dark theme, so the
/// status bar icons are always light.
AppBar hijriAppBar(String title) => AppBar(
  backgroundColor: HijriPalette.deep,
  foregroundColor: Colors.white,
  elevation: 0,
  scrolledUnderElevation: 0,
  systemOverlayStyle: const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
  ),
  title: Text(
    title,
    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
  ),
);

/// Gradient header with a faint gold crescent, painted in code.
class HijriHeader extends StatelessWidget {
  const HijriHeader({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [HijriPalette.deep, HijriPalette.emerald],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            color: HijriPalette.deep.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: CustomPaint(
        painter: const _SkyPainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            NoorSpacing.lg,
            NoorSpacing.sm,
            NoorSpacing.lg,
            NoorSpacing.lg,
          ),
          child: child,
        ),
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  const _SkyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width - 58, 64);
    canvas
      ..saveLayer(Offset.zero & size, Paint())
      ..drawCircle(
        c,
        46,
        Paint()..color = HijriPalette.gold.withValues(alpha: 0.18),
      )
      ..drawCircle(
        c.translate(18, -10),
        40,
        Paint()..blendMode = BlendMode.clear,
      )
      ..restore();
    final star = Paint()..color = HijriPalette.gold.withValues(alpha: 0.4);
    for (final p in const [
      Offset(0.56, 0.2),
      Offset(0.7, 0.5),
      Offset(0.46, 0.7),
      Offset(0.84, 0.86),
    ]) {
      canvas.drawCircle(
        Offset(size.width * p.dx, size.height * p.dy),
        1.8,
        star,
      );
    }
  }

  @override
  bool shouldRepaint(_SkyPainter oldDelegate) => false;
}

/// Fades and lifts its child in when it first appears. Higher [index] values
/// take slightly longer, so a column of cards settles one after another.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 360 + index * 90),
      curve: NoorMotion.curve,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, (1 - v) * 16),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Section title with a short gold bar.
class HijriSection extends StatelessWidget {
  const HijriSection(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, NoorSpacing.lg, 4, NoorSpacing.sm),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              color: HijriPalette.gold,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: NoorSpacing.sm),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card with a soft shadow and a thin outline. [accent] gives it a gold edge.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding,
    this.accent = false,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(22);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: NoorShadows.soft(theme.brightness),
      ),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: accent
                ? HijriPalette.gold.withValues(alpha: 0.8)
                : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: padding == null
            ? child
            : Padding(padding: padding!, child: child),
      ),
    );
  }
}

/// Round emerald badge with a gold icon.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.size = 44});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [HijriPalette.emerald, HijriPalette.deep],
        ),
        border: Border.all(color: HijriPalette.gold.withValues(alpha: 0.8)),
      ),
      child: Icon(icon, color: HijriPalette.gold, size: size * 0.48),
    );
  }
}

/// Small gold pill, for countdowns and event names.
class HijriChip extends StatelessWidget {
  const HijriChip(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: HijriPalette.gold.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(NoorRadius.chip),
        border: Border.all(color: HijriPalette.gold.withValues(alpha: 0.55)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: hijriGoldText(context),
          fontWeight: FontWeight.w800,
          fontSize: 12.5,
        ),
      ),
    );
  }
}
