import 'package:flutter/material.dart';

import '../../../app/design_system/noor_tokens.dart';
import 'hijri_widgets.dart';

/// A short, source-labelled reminder for the final ten nights.
/// It deliberately does not assign Laylatul Qadr to a fixed calendar date.
class RamadanLastTenNightsCard extends StatelessWidget {
  const RamadanLastTenNightsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SoftCard(
      padding: const EdgeInsets.all(NoorSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              IconBadge(Icons.nights_stay_rounded),
              SizedBox(width: NoorSpacing.sm),
              Expanded(
                child: Text(
                  'The last ten nights',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: NoorSpacing.sm),
          Text(
            'Seek Laylatul Qadr throughout the last ten nights, especially '
            'the odd nights. Do not assume it is fixed to one particular date.',
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.45),
          ),
          const SizedBox(height: NoorSpacing.md),
          const Text(
            'Aisha (may Allah be pleased with her) asked what to say if she '
            'knew which night was Laylatul Qadr. The Prophet ﷺ taught this dua:',
            style: TextStyle(height: 1.45),
          ),
          const SizedBox(height: NoorSpacing.md),
          const Text(
            'اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي',
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(fontSize: 23, height: 1.9),
          ),
          const SizedBox(height: NoorSpacing.sm),
          const Text(
            'Allahumma innaka ‘afuwwun tuhibbul-‘afwa fa‘fu ‘anni.',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w700, height: 1.5),
          ),
          const SizedBox(height: NoorSpacing.xs),
          const Text(
            'O Allah, You are Most Forgiving, and You love forgiveness, '
            'so forgive me.',
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.45),
          ),
          const SizedBox(height: NoorSpacing.sm),
          Text(
            'Jami‘ at-Tirmidhi 3513 (Hasan Sahih). Seeking Laylatul Qadr in '
            'the odd nights of the last ten is reported in Sahih al-Bukhari 2017.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }
}
