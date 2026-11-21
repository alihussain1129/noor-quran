import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_colors.dart';
import '../../../core/content/content_models.dart';
import '../../../core/content/content_providers.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/fade_slide_in.dart';

class SourcesScreen extends ConsumerWidget {
  const SourcesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final registry = ref.watch(contentRegistryProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l.itemSources)),
      body: registry.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (entries) => ListView(
          padding: const EdgeInsets.all(NoorSpacing.md),
          children: [
            Text(
              l.sourcesIntro,
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.5),
            ),
            const SizedBox(height: NoorSpacing.md),
            for (var i = 0; i < entries.length; i++) ...[
              FadeSlideIn(
                index: i + 1,
                child: _SourceCard(entry: entries[i]),
              ),
              const SizedBox(height: NoorSpacing.md),
            ],
          ],
        ),
      ),
    );
  }
}

String _statusLabel(AppLocalizations l, VerificationStatus s) => switch (s) {
  VerificationStatus.unverified => l.statusUnverified,
  VerificationStatus.licencePending => l.statusLicencePending,
  VerificationStatus.verified => l.statusVerified,
  VerificationStatus.rejected => l.statusRejected,
};

Color _statusColor(ColorScheme cs, VerificationStatus s) => switch (s) {
  VerificationStatus.unverified => cs.onSurfaceVariant,
  VerificationStatus.licencePending => NoorColors.gold,
  VerificationStatus.verified => cs.primary,
  VerificationStatus.rejected => cs.error,
};

String _permission(AppLocalizations l, bool? v) =>
    v == null ? l.permissionUnknown : (v ? l.permissionYes : l.permissionNo);

/// Translation and tafseer packs are third-party texts with their own terms.
bool _isPackCategory(String category) =>
    category == 'translation' || category == 'tafseer';

class _SourceCard extends StatelessWidget {
  const _SourceCard({required this.entry});
  final RegistryEntry entry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final licence = entry.licence;
    final status = licence?.status ?? VerificationStatus.unverified;
    final color = _statusColor(cs, status);

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(NoorSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(NoorRadius.card),
        boxShadow: NoorShadows.soft(Theme.of(context).brightness),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.source.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(NoorRadius.chip),
                ),
                child: Text(
                  licence == null ? l.noLicenceRecord : _statusLabel(l, status),
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          if (entry.source.url != null) ...[
            const SizedBox(height: 6),
            SelectableText(
              entry.source.url!,
              style: TextStyle(color: cs.primary, fontSize: 13),
            ),
          ],
          const SizedBox(height: 4),
          row(
            l.redistributionLabel,
            _permission(l, licence?.redistributionAllowed),
          ),
          row(l.offlineLabel, _permission(l, licence?.offlineStorageAllowed)),
          if (entry.source.notes != null) ...[
            const SizedBox(height: 10),
            Text(
              entry.source.notes!,
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.45),
            ),
          ],
          if (_isPackCategory(entry.source.category) && !entry.canBundle) ...[
            const SizedBox(height: 10),
            Container(
              key: const ValueKey('not-cleared-release'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: NoorColors.gold.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(NoorRadius.chip),
              ),
              child: Text(
                'Reported non-commercial. Not cleared for release.',
                style: TextStyle(
                  color: cs.onSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                entry.canBundle
                    ? Icons.check_circle_rounded
                    : Icons.block_rounded,
                size: 18,
                color: entry.canBundle ? cs.primary : cs.error,
              ),
              const SizedBox(width: 6),
              Text(
                entry.canBundle ? l.canBundleYes : l.canBundleNo,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: entry.canBundle ? cs.primary : cs.error,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
