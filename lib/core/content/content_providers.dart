import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import 'content_models.dart';
import 'content_registry_repository.dart';
import '../storage/prefs.dart';
import '../../features/wallpaper_studio/data/wallpaper_backgrounds.dart';
import '../../features/wallpaper_studio/data/wallpaper_library.dart';

/// Overridden in main() with the opened database.
final databaseProvider = Provider<Database>(
  (ref) => throw UnimplementedError('databaseProvider not overridden'),
);

final contentRegistryRepositoryProvider = Provider<ContentRegistryRepository>(
  (ref) => ContentRegistryRepository(ref.watch(databaseProvider)),
);

final contentRegistryProvider = FutureProvider<List<RegistryEntry>>(
  (ref) => ref.watch(contentRegistryRepositoryProvider).entries(),
);

final offlineContentSummaryProvider = FutureProvider<OfflineContentSummary>(
  (ref) => ref.watch(contentRegistryRepositoryProvider).offlineSummary(),
);

class OfflineWallpaperSummary {
  const OfflineWallpaperSummary({
    required this.savedCount,
    required this.savedBytes,
    required this.builtInCount,
  });

  final int savedCount;
  final int savedBytes;
  final int builtInCount;
}

final offlineWallpaperSummaryProvider = FutureProvider<OfflineWallpaperSummary>(
  (ref) async {
    final prefs = ref.watch(sharedPrefsProvider);
    final entries = await WallpaperLibraryStore(prefs).load();
    return OfflineWallpaperSummary(
      savedCount: entries.length,
      savedBytes: entries.fold<int>(0, (sum, entry) => sum + entry.size),
      builtInCount: wallpaperBackgrounds.length,
    );
  },
);
