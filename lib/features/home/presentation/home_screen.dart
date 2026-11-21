import 'package:flutter/material.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_colors.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(NoorSpacing.md),
          children: [
            const SizedBox(height: NoorSpacing.sm),
            Row(
              children: [
                Text(
                  'نور',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(width: NoorSpacing.sm),
                Text(
                  'Noor',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: NoorSpacing.md),
            Container(
              padding: const EdgeInsets.all(NoorSpacing.lg),
              decoration: BoxDecoration(
                gradient: NoorColors.heroGradient,
                borderRadius: BorderRadius.circular(NoorRadius.card),
                boxShadow: NoorShadows.glow(),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Your Daily Light.',
                    style: TextStyle(
                      color: NoorColors.gold,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: NoorSpacing.sm),
                  Text(
                    'Prayer times, Quran and daily remembrance will appear here.',
                    style: TextStyle(
                      color: NoorColors.ivory.withValues(alpha: 0.92),
                      fontSize: 18,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: NoorSpacing.md),
            Text(
              'Dashboard cards arrive in M1 (layout) and M4 (prayer data).',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
