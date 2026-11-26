import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/content/content_providers.dart';
import '../../../core/content/tafseer_prebuilt_loader.dart';
import '../../../core/content/tafseer_prebuilt_opener.dart'
    show PrebuiltOpenResult;
import 'tafseer_blocks_repository.dart';

export 'tafseer_blocks_repository.dart'
    show TafseerBlock, TafseerBlocksPackInfo;

/// A prebuilt tafseer database copied to the phone with adb. It is used only
/// when its licence is cleared and its checksum matches. Otherwise null, and
/// the app behaves as if it did not exist. Read once per app start.
final tafseerPrebuiltProvider = FutureProvider<PrebuiltOpenResult?>((
  ref,
) async {
  try {
    final dir = Directory(tafseerPrebuiltImportDirPath);
    if (!dir.existsSync()) return null;
    final r = await loadPrebuiltTafseer(
      factory: databaseFactory,
      appDb: ref.watch(databaseProvider),
      importDir: dir,
      databasesPath: await getDatabasesPath(),
      sourceId: saadiPrebuiltSourceId,
      fileName: saadiPrebuiltFileName,
    );
    if (r != null) ref.onDispose(() => r.db.close());
    return r;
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
