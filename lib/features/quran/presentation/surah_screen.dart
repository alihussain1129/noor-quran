import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../data/quran_models.dart';
import '../data/quran_providers.dart';
import '../data/surah_names.dart';

class SurahScreen extends ConsumerWidget {
  const SurahScreen({super.key, required this.number});
  final int number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final valid = number >= 1 && number <= surahNames.length;
    final name = valid ? surahNames[number - 1] : '';
    final ayahs = ref.watch(surahAyahsProvider(number));
    final bismillah = ref
        .watch(bismillahProvider)
        .maybeWhen(data: (v) => v, orElse: () => null);

    return Scaffold(
      appBar: AppBar(title: Text('${l.surahWord} $number · $name')),
      body: ayahs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => ListView.builder(
          padding: const EdgeInsets.all(NoorSpacing.md),
          itemCount: list.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              final b = bismillah;
              if (number == 1 || number == 9 || b == null) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  b,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(fontSize: 28, height: 2),
                ),
              );
            }
            if (i == list.length + 1) {
              return _Credit(text: l.quranCredit);
            }
            return _AyahTile(ayah: list[i - 1]);
          },
        ),
      ),
    );
  }
}

class _AyahTile extends StatelessWidget {
  const _AyahTile({required this.ayah});
  final Ayah ayah;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                ayah.text,
                style: const TextStyle(fontSize: 26, height: 2),
              ),
            ),
            const SizedBox(width: 10),
            CircleAvatar(
              radius: 14,
              backgroundColor: cs.primary.withValues(alpha: 0.12),
              child: Text(
                '${ayah.number}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: cs.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Credit extends StatelessWidget {
  const _Credit({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: TextStyle(color: cs.onSurfaceVariant, height: 1.5)),
          const SizedBox(height: 6),
          SelectableText(
            'https://tanzil.net',
            style: TextStyle(color: cs.primary),
          ),
        ],
      ),
    );
  }
}
