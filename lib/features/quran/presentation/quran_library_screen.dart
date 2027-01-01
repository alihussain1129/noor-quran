import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../audio/quran_audio_controller.dart';
import '../data/bookmark_providers.dart';
import '../data/reading_position.dart';
import '../data/surah_names.dart';
import '../data/surah_meta_data.dart';
import 'quran_downloads_screen.dart';

/// Saved Quran content is grouped by purpose: bookmarks, offline downloads,
/// and a local history of recently visited Ayahs.
class QuranLibraryScreen extends ConsumerWidget {
  const QuranLibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: .55),
                borderRadius: BorderRadius.circular(18),
              ),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                labelColor: colors.onPrimary,
                unselectedLabelColor: colors.onSurfaceVariant,
                labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                tabs: const [
                  Tab(icon: Icon(Icons.bookmark_outline_rounded), text: 'Bookmarks'),
                  Tab(icon: Icon(Icons.download_outlined), text: 'Downloads'),
                  Tab(icon: Icon(Icons.history_rounded), text: 'History'),
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                const _BookmarksLibraryTab(),
                QuranDownloadsScreen(
                  onBrowseRecitations: () => context.go('/quran?tab=listen'),
                ),
                const _ReadingHistoryTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BookmarksLibraryTab extends ConsumerWidget {
  const _BookmarksLibraryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final bookmarks = ref.watch(bookmarksProvider);
    return bookmarks.when(
      loading: () => const Center(child: CircularProgressIndicator.adaptive()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Could not load bookmarks: $error', textAlign: TextAlign.center),
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bookmark_border_rounded, size: 42, color: colors.primary),
                  const SizedBox(height: 12),
                  Text('Your bookmarks', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('Save an Ayah from the reader and it will appear here.', textAlign: TextAlign.center, style: TextStyle(color: colors.onSurfaceVariant)),
                ],
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.primaryContainer.withValues(alpha: .55),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Icon(Icons.menu_book_rounded, color: colors.primary, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Your Bookmarks', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                        Text('${items.length} saved Ayah${items.length == 1 ? '' : 's'}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (final item in items)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                elevation: 0,
                child: ListTile(
                  leading: Icon(Icons.star_rounded, color: colors.tertiary),
                  title: Text(surahNames[item.surah - 1], style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('Ayah ${item.ayah}'),
                  trailing: IconButton(
                    tooltip: 'Remove bookmark',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () async {
                      await ref.read(bookmarkRepositoryProvider).remove(item.surah, item.ayah);
                      ref.invalidate(bookmarksProvider);
                    },
                  ),
                  onTap: () => context.push('/quran/surah/${item.surah}?ayah=${item.ayah}'),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ReadingHistoryTab extends ConsumerWidget {
  const _ReadingHistoryTab();

  String _visitedAt(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp).toLocal();
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/${date.year} · $hour:$minute';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final history = ref.watch(readingHistoryProvider);
    final audio = QuranAudioController.instance;

    return AnimatedBuilder(
      animation: audio,
      builder: (context, _) {
        final playingSurah = audio.playingSurah;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Reading history',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (history.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('Clear reading history?'),
                          content: const Text(
                            'This removes saved reading visits from this device. '
                            'Your current reading position stays unchanged.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, true),
                              child: const Text('Clear'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        await ref.read(readingHistoryProvider.notifier).clear();
                      }
                    },
                    child: const Text('Clear'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (history.isEmpty)
              const _LibraryEmptyState(
                message:
                    'Surahs you read will appear here, with the last Ayah you visited.',
              )
            else
              for (final entry in history.take(20))
                Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 7),
                  child: ListTile(
                    leading: Icon(
                      Icons.menu_book_rounded,
                      color: colors.primary,
                    ),
                    title: Text(
                      surahMetaData[entry.surah - 1].transliteration,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'Ayah ${entry.ayah} · ${_visitedAt(entry.visitedAt)}',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(
                      '/quran/surah/${entry.surah}?ayah=${entry.ayah}',
                    ),
                  ),
                ),
            const SizedBox(height: 18),
            Text(
              'Listening now',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            if (playingSurah != null &&
                playingSurah >= 1 &&
                playingSurah <= surahMetaData.length)
              Card(
                elevation: 0,
                child: ListTile(
                  leading: Icon(
                    Icons.headphones_rounded,
                    color: colors.primary,
                  ),
                  title: Text(
                    surahMetaData[playingSurah - 1].transliteration,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('Current recitation'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(
                    audio.isExternalPlayback
                        ? '/quran/surah/$playingSurah?ayah=${audio.currentAyah ?? 1}'
                        : '/quran/audio/surah/$playingSurah',
                  ),
                ),
              )
            else
              const _LibraryEmptyState(
                message:
                    'Your active recitation will appear here while audio is playing.',
              ),
          ],
        );
      },
    );
  }
}

class _LibraryEmptyState extends StatelessWidget {
  const _LibraryEmptyState({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
    child: Text(message, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
  );
}
