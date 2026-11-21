import 'package:flutter/material.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_colors.dart';
import '../../../core/localization/generated/app_localizations.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(l.aboutTitle)),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.lg),
        children: [
          Center(
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                gradient: NoorColors.heroGradient,
                borderRadius: BorderRadius.circular(28),
                boxShadow: NoorShadows.glow(),
              ),
              alignment: Alignment.center,
              child: const Text(
                'نور',
                style: TextStyle(
                  color: NoorColors.gold,
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: NoorSpacing.lg),
          Center(
            child: Text(
              l.tagline,
              style: TextStyle(
                color: cs.primary,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
          ),
          const SizedBox(height: NoorSpacing.lg),
          Text(l.aboutBody, style: const TextStyle(fontSize: 16, height: 1.6)),
          const SizedBox(height: NoorSpacing.md),
          Text(
            l.aboutFonts,
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.5),
          ),
        ],
      ),
    );
  }
}
