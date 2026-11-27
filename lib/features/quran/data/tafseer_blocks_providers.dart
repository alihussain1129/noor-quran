import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/content/content_providers.dart';
import '../../../core/content/tafseer_prebuilt_bundled.dart';
import '../../../core/content/tafseer_prebuilt_loader.dart';
import '../../../core/content/tafseer_prebuilt_opener.dart'
    show PrebuiltOpenResult, isTafseerSourceCleared;
import 'tafseer_blocks_repository.dart';

export 'tafseer_blocks_repository.dart'
    show TafseerBlock, TafseerBlocksPackInfo;

/// The staged copy is only an input to the loader, so it never outlives it.
void _removeStaging(Directory dir) {
  try {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  } catch (_) {}
}

/// Opens bundled prebuilt tafseer when present and licensed.
/// Preserves the existing ADB import folder as a fallback.
final tafseerPrebuiltProvider = FutureProvider<PrebuiltOpenResult?>((
  ref,
) async {
  try {
    final appDb = ref.watch(databaseProvider);
    final databasesPath = await getDatabasesPath();

    final licenceCleared = await isTafseerSourceCleared(
      appDb,
      saadiPrebuiltSourceId,
    );

    Directory importDir = Directory(tafseerPrebuiltImportDirPath);
    final bundledDir = Directory(
      '$databasesPath/tafseer_prebuilt_bundled_source',
    );
    if (!licenceCleared) _removeStaging(bundledDir);

    if (licenceCleared) {
      final staged = await stageBundledPrebuiltTafseer(
        stagingDir: bundledDir,
        fileName: saadiPrebuiltFileName,
      );

      if (staged != null) {
        importDir = staged;
      }
    }

    if (!importDir.existsSync()) return null;

    final result = await loadPrebuiltTafseer(
      factory: databaseFactory,
      appDb: appDb,
      importDir: importDir,
      databasesPath: databasesPath,
      sourceId: saadiPrebuiltSourceId,
      fileName: saadiPrebuiltFileName,
    );
    _removeStaging(bundledDir);

    if (result != null) {
      ref.onDispose(() => result.db.close());
    }

    return result;
  } catch (_) {
    return null;
  }
});

final tafseerBlocksRepositoryProvider = Provider<TafseerBlocksRepository>((
  ref,
) {
  final pre = ref
      .watch(tafseerPrebuiltProvider)
      .maybeWhen(data: (v) => v, orElse: () => null);

  return TafseerBlocksRepository(
    ref.watch(databaseProvider),
    prebuilt: pre?.db,
    prebuiltPackIds: pre == null ? const {} : {pre.manifest.packId},
  );
});

final tafseerBlocksPacksProvider = FutureProvider<List<TafseerBlocksPackInfo>>(
  (ref) => ref.watch(tafseerBlocksRepositoryProvider).packs(),
);

final tafseerBlocksForAyahProvider =
    FutureProvider.family<
      List<TafseerBlock>,
      ({String pack, int surah, int ayah})
    >(
      (ref, k) => ref
          .watch(tafseerBlocksRepositoryProvider)
          .forAyah(k.pack, k.surah, k.ayah),
    );

final tafseerBlocksForSurahProvider =
    FutureProvider.family<List<TafseerBlock>, ({String pack, int surah})>(
      (ref, k) =>
          ref.watch(tafseerBlocksRepositoryProvider).forSurah(k.pack, k.surah),
    );
