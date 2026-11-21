import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../data/bookmark_providers.dart';
import '../data/surah_names.dart';

class BookmarksScreen extends ConsumerWidget {
  const BookmarksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final items = ref.watch(bookmarksProvider);
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).itemBookmarks)),
      body: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(NoorSpacing.lg),
                child: Text(
                  AppLocalizations.of(context).bookmarksEmpty,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, height: 1.5),
                ),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(NoorSpacing.md),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final b = list[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(Icons.bookmark_rounded, color: cs.primary),
                  title: Text(
                    surahNames[b.surah - 1],
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    AppLocalizations.of(context).bookmarksAyahN(b.ayah),
                  ),
                  trailing: IconButton(
                    tooltip: AppLocalizations.of(context).readerBookmarkRemove,
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () async {
                      await ref
                          .read(bookmarkRepositoryProvider)
                          .remove(b.surah, b.ayah);
                      ref.invalidate(bookmarksProvider);
                    },
                  ),
                  onTap: () => unawaited(
                    context.push('/quran/surah/${b.surah}?ayah=${b.ayah}'),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
