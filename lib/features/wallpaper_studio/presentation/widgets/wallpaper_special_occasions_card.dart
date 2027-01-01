import 'package:flutter/material.dart';

import '../../../../app/design_system/noor_tokens.dart';

/// Explains the automatic one-item content override used on Islamic occasions.
class WallpaperSpecialOccasionsCard extends StatelessWidget {
  const WallpaperSpecialOccasionsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(NoorSpacing.sm + 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.event_available_rounded,
              color: Theme.of(context).colorScheme.primary,
              size: 21,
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
                  SizedBox(height: 3),
                  Text(
                    'On recognised dates including Ramadan, its last ten nights, Eid, Arafah, Ashura and other recognised dates, Noor temporarily shows one relevant Quran Ayah or verified Hadith, then returns to your usual content preference.',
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
