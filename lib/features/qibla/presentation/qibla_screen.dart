import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_reader_palette.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/noor_backdrop.dart';
import '../../../shared/widgets/noor_panel.dart';
import '../../prayer/data/prayer_settings.dart';
import '../data/qibla_providers.dart';

class QiblaScreen extends ConsumerWidget {
  const QiblaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final p = NoorReaderPalette.of(context);
    final s = ref.watch(prayerSettingsProvider);

    return NoorBackdrop(
      palette: p,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          foregroundColor: p.accentText,
          title: Text(
            l.itemQibla,
            style: TextStyle(
              color: p.text,
              fontWeight: FontWeight.w800,
              fontSize: 24,
            ),
          ),
        ),
        body: !s.hasLocation
            ? _NeedLocation(palette: p)
            : _CompassBody(
                palette: p,
                qibla: qiblaBearing(s.latitude!, s.longitude!),
              ),
      ),
    );
  }
}

class _NeedLocation extends StatelessWidget {
  const _NeedLocation({required this.palette});
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.all(NoorSpacing.md),
      children: [
        NoorPanel(
          palette: palette,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.qiblaNeedLocation,
                style: TextStyle(color: palette.muted, height: 1.45),
              ),
              const SizedBox(height: NoorSpacing.md),
              FilledButton(
                onPressed: () => context.go('/prayer'),
                child: Text(l.qiblaOpenPrayer),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CompassBody extends ConsumerWidget {
  const _CompassBody({required this.palette, required this.qibla});
  final NoorReaderPalette palette;
  final double qibla;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = palette;
    final l = AppLocalizations.of(context);
    final heading = ref.watch(compassHeadingProvider);
    final h = heading.maybeWhen<double?>(data: (v) => v, orElse: () => null);
    final waiting = heading.isLoading;

    // Signed difference in degrees, -180..180.
    final diff = h == null ? null : ((qibla - h + 540) % 360) - 180;
    final aligned = diff != null && diff.abs() <= 3;

    return ListView(
      padding: const EdgeInsets.all(NoorSpacing.md),
      children: [
        NoorPanel(
          palette: p,
          child: Column(
            children: [
              Text(
                l.qiblaDirection,
                style: TextStyle(color: p.muted, fontWeight: FontWeight.w700),
              ),
              Text(
                '${qibla.round()}°',
                style: TextStyle(
                  color: p.accentText,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (h != null) ...[
                const SizedBox(height: NoorSpacing.sm),
                Icon(Icons.arrow_drop_down_rounded, color: p.accent, size: 40),
                SizedBox(
                  width: 280,
                  height: 280,
                  child: Transform.rotate(
                    angle: -h * math.pi / 180,
                    child: CustomPaint(
                      painter: _DialPainter(
                        ring: p.line,
                        tick: p.muted,
                        accent: p.accent,
                        text: p.text,
                        qibla: qibla,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: NoorSpacing.sm),
                Text(
                  aligned ? l.qiblaAligned : l.qiblaCalibrate,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: aligned ? p.accentText : p.muted,
                    fontWeight: aligned ? FontWeight.w800 : FontWeight.w400,
                    height: 1.4,
                  ),
                ),
              ] else ...[
                const SizedBox(height: NoorSpacing.sm),
                if (!waiting) ...[
                  SizedBox(
                    width: 280,
                    height: 280,
                    child: CustomPaint(
                      painter: _DialPainter(
                        ring: p.line,
                        tick: p.muted,
                        accent: p.accent,
                        text: p.text,
                        qibla: qibla,
                      ),
                    ),
                  ),
                  const SizedBox(height: NoorSpacing.sm),
                  Text(
                    l.qiblaStaticDial,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.muted, height: 1.45),
                  ),
                  const SizedBox(height: NoorSpacing.sm),
                ],
                Text(
                  waiting ? l.qiblaWaiting : l.qiblaNoSensor,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.muted, height: 1.45),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: NoorSpacing.md),
        Text(
          l.qiblaNote,
          style: TextStyle(color: p.muted, height: 1.45, fontSize: 12.5),
        ),
        const SizedBox(height: NoorSpacing.lg),
      ],
    );
  }
}

class _DialPainter extends CustomPainter {
  const _DialPainter({
    required this.ring,
    required this.tick,
    required this.accent,
    required this.text,
    required this.qibla,
  });
  final Color ring;
  final Color tick;
  final Color accent;
  final Color text;
  final double qibla;

  Offset _at(Offset c, double r, double deg) {
    final a = deg * math.pi / 180 - math.pi / 2;
    return Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 4;

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ring,
    );

    final tickPaint = Paint()
      ..strokeWidth = 1.5
      ..color = tick;
    for (var d = 0; d < 360; d += 10) {
      final len = d % 90 == 0 ? 16.0 : (d % 30 == 0 ? 11.0 : 6.0);
      canvas.drawLine(
        _at(c, r, d.toDouble()),
        _at(c, r - len, d.toDouble()),
        tickPaint,
      );
    }

    final north = TextPainter(
      text: TextSpan(
        text: 'N',
        style: TextStyle(
          color: text,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final np = _at(c, r - 32, 0);
    north.paint(canvas, np - Offset(north.width / 2, north.height / 2));

    final tip = _at(c, r - 26, qibla);
    canvas.drawLine(
      c,
      tip,
      Paint()
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = accent,
    );
    canvas.drawCircle(tip, 11, Paint()..color = accent);
    canvas.drawCircle(c, 6, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.qibla != qibla ||
      old.ring != ring ||
      old.tick != tick ||
      old.accent != accent ||
      old.text != text;
}
