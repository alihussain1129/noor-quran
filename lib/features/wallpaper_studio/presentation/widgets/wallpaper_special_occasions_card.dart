import 'package:flutter/material.dart';

import '../../../../app/design_system/noor_tokens.dart';

/// Explains the automatic one-item content override used on Islamic occasions.
class WallpaperSpecialOccasionsCard extends StatelessWidget {
  const WallpaperSpecialOccasionsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(NoorSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.event_available_rounded,
              color: Theme.of(context).colorScheme.primary,
              size: 26,
            ),
            const SizedBox(width: NoorSpacing.md),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Special Islamic occasions',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'During Ramadan, its last ten nights, Eid, the Day of Arafah, Ashura and other recognised dates, Noor automatically chooses relevant Quran Ayat or verified Hadith. Each update shows one item only, then your usual content preference resumes.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
