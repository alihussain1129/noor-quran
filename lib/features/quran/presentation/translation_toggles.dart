import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../data/translation_providers.dart';
import '../data/translation_settings.dart';

/// Every installed pack has an individual visibility switch. English also
/// has a master switch, off by default. Hidden packs stay installed.
class TranslationToggles extends ConsumerWidget {
  const TranslationToggles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(translationPacksProvider).when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
      error: (_, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppLocalizations.of(context).quranTranslationsLoadError),
          TextButton(
            onPressed: () => ref.invalidate(translationPacksProvider),
            child: Text(AppLocalizations.of(context).quranTryAgain),
          ),
        ],
      ),
      data: (packs) {
        if (packs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              AppLocalizations.of(context).readerNoTranslationPacks,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          );
        }
        final hidden = ref.watch(hiddenTranslationsProvider);
        final notifier = ref.read(hiddenTranslationsProvider.notifier);
        final showEnglish = ref.watch(showEnglishProvider);
        final hasEnglish = packs.any(isEnglishPack);
        final listed = orderedTranslations(packs);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            if (hasEnglish)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(AppLocalizations.of(context).quranEnglishTranslation),
                subtitle: Text(
                  AppLocalizations.of(context).quranShowEnglishSubtitle,
                ),
                value: showEnglish,
                onChanged: (v) =>
                    unawaited(ref.read(showEnglishProvider.notifier).set(v)),
              ),
            Text(AppLocalizations.of(context).readerTranslations),
            for (final pack in listed)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(pack.translator),
                subtitle: Text(pack.title),
                value: !hidden.contains(pack.id),
                onChanged: (v) => unawaited(notifier.setVisible(pack.id, v)),
              ),
          ],
        );
      },
    );
  }
}
