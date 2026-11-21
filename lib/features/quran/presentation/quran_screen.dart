import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../data/quran_providers.dart';
import '../data/reading_position.dart';
import '../data/surah_names.dart';

class QuranScreen extends ConsumerWidget {
  const QuranScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final surahs = ref.watch(surahListProvider);
    final last = ref.watch(lastReadProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l.quranReaderTitle),
        actions: [
          IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => context.push('/quran/search'),
          ),
          IconButton(
            tooltip: 'Bookmarks',
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: () => context.push('/quran/bookmarks'),
          ),
        ],
      ),
      body: surahs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(NoorSpacing.lg),
                child: Text(
                  l.quranNotInstalled,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, height: 1.5),
                ),
              ),
            );
          }
          final showCard =
              last != null &&
              last.surah >= 1 &&
              last.surah <= surahNames.length;
          final offset = showCard ? 1 : 0;
          return ListView.builder(
            padding: const EdgeInsets.all(NoorSpacing.md),
            itemCount: list.length + offset,
            itemBuilder: (context, i) {
              if (showCard && i == 0) {
                return _ContinueCard(position: last);
              }
              final s = list[i - offset];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: cs.primary.withValues(alpha: 0.12),
                    child: Text(
                      '${s.number}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: cs.primary,
                      ),
                    ),
                  ),
                  title: Text(
                    s.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('${s.ayahCount} ${l.versesWord}'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/quran/surah/${s.number}'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.position});
  final ReadingPosition position;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: cs.primary.withValues(alpha: 0.10),
      child: ListTile(
        leading: Icon(Icons.bookmark_rounded, color: cs.primary),
        title: const Text(
          'Continue reading',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${surahNames[position.surah - 1]} · Ayah ${position.ayah}',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.push(
          '/quran/surah/${position.surah}?ayah=${position.ayah}',
        ),
      ),
    );
  }
}
