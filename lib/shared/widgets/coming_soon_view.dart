import 'package:flutter/material.dart';

import '../../app/design_system/noor_tokens.dart';
import '../../core/localization/generated/app_localizations.dart';
import 'fade_slide_in.dart';

class ComingSoonView extends StatelessWidget {
  const ComingSoonView({
    super.key,
    required this.title,
    required this.icon,
    required this.milestone,
  });

  final String title;
  final IconData icon;
  final String milestone;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      body: Center(
        child: FadeSlideIn(
          index: 0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  boxShadow: NoorShadows.soft(Theme.of(context).brightness),
                ),
                child: Icon(icon, size: 44, color: cs.primary),
              ),
              const SizedBox(height: NoorSpacing.lg),
              Text(
                l.notBuiltYet,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: NoorSpacing.xs),
              Text(
                l.plannedFor(milestone),
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
