import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/content/content_providers.dart';

class OfflineContentScreen extends ConsumerWidget {
  const OfflineContentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final summary = ref.watch(offlineContentSummaryProvider);
    final wallpapers = ref.watch(offlineWallpaperSummaryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads & offline content'),
        actions: [
          IconButton(
            tooltip: 'Refresh local status',
            onPressed: () {
            ref.invalidate(offlineContentSummaryProvider);
            ref.invalidate(offlineWallpaperSummaryProvider);
          },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: summary.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(NoorSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.storage_rounded, size: 40),
                const SizedBox(height: NoorSpacing.sm),
                const Text('Could not read local content status.'),
                const SizedBox(height: NoorSpacing.sm),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                TextButton(
                  onPressed: () => ref.invalidate(offlineContentSummaryProvider),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
        data: (data) => ListView(
          padding: const EdgeInsets.all(NoorSpacing.md),
          children: [
            Container(
              padding: const EdgeInsets.all(NoorSpacing.lg),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(NoorRadius.card),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.offline_pin_rounded, color: cs.onPrimaryContainer, size: 30),
                  const SizedBox(width: NoorSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your content stays yours',
                          style: TextStyle(
                            color: cs.onPrimaryContainer,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Noor reads installed content from this device. Internet is only needed when you choose to fetch or refresh something.',
                          style: TextStyle(
                            color: cs.onPrimaryContainer,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: NoorSpacing.lg),
            Text(
              'Stored on this device',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: NoorSpacing.sm),
            _CountTile(
              icon: Icons.menu_book_rounded,
              title: 'Quran verses',
              subtitle: 'Arabic text currently stored in the local Quran database',
              count: data.quranAyahCount,
            ),
            _CountTile(
              icon: Icons.headphones_rounded,
              title: 'Downloaded recitations',
              subtitle: 'Audio tracks marked downloaded with a local file path',
              count: data.downloadedAudioCount,
            ),
            _CountTile(
              icon: Icons.library_books_rounded,
              title: 'Installed content versions',
              subtitle: 'Content packs recorded as installed in the local registry',
              count: data.installedPackCount,
            ),
            const SizedBox(height: NoorSpacing.sm),
            wallpapers.when(
              loading: () => const Card(
                child: ListTile(
                  leading: Icon(Icons.wallpaper_rounded),
                  title: Text('Wallpaper library'),
                  subtitle: Text('Checking saved wallpapers…'),
                ),
              ),
              error: (_, _) => const Card(
                child: ListTile(
                  leading: Icon(Icons.wallpaper_rounded),
                  title: Text('Wallpaper library'),
                  subtitle: Text('Saved wallpapers are stored separately.'),
                ),
              ),
              data: (wallpaper) => _CountTile(
                icon: Icons.wallpaper_rounded,
                title: 'Saved wallpapers',
                subtitle: '${wallpaper.builtInCount} built-in scenes · ${(wallpaper.savedBytes / (1024 * 1024)).toStringAsFixed(1)} MB in ${wallpaper.savedCount} imported/downloaded images',
                count: wallpaper.savedCount,
              ),
            ),
            const SizedBox(height: NoorSpacing.lg),
            Text(
              'Works offline after saving',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: NoorSpacing.sm),
            const _OfflineFeatureTile(
              icon: Icons.access_time_filled_rounded,
              title: 'Prayer times & reminders',
              detail: 'Use saved location and calculation settings; alarms are scheduled on the device.',
            ),
            const _OfflineFeatureTile(
              icon: Icons.wallpaper_rounded,
              title: 'Wallpapers',
              detail: 'Built-in, imported, and completed downloads stay available for local rotation.',
            ),
            const _OfflineFeatureTile(
              icon: Icons.bookmark_rounded,
              title: 'Bookmarks & reading progress',
              detail: 'Your personal reading state is stored locally.',
            ),
            const SizedBox(height: NoorSpacing.lg),
            Container(
              padding: const EdgeInsets.all(NoorSpacing.md),
              decoration: BoxDecoration(
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(NoorRadius.card),
              ),
              child: Text(
                'A refresh here checks local records only; it does not use the internet or start a download. Wallpaper storage reports the app-managed imported/downloaded collection and built-in scene count; generated wallpaper layers and other private files are not included in that size.',
                style: TextStyle(color: cs.onSurfaceVariant, height: 1.45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.count,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final int count;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: Icon(icon, color: cs.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: Text(
          count.toString(),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: cs.primary,
              ),
        ),
      ),
    );
  }
}

class _OfflineFeatureTile extends StatelessWidget {
  const _OfflineFeatureTile({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: Icon(icon, color: cs.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(detail),
      ),
    );
  }
}
