import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/fonts/indopak_font_download_service.dart';

import '../../../core/content/content_providers.dart';
import 'quran_models.dart';
import 'quran_repository.dart';

final quranRepositoryProvider = Provider<QuranRepository>(
  (ref) => QuranRepository(ref.watch(databaseProvider)),
);

final surahListProvider = FutureProvider<List<SurahInfo>>(
  (ref) => ref.watch(quranRepositoryProvider).surahs(),
);

final surahAyahsProvider = FutureProvider.family<List<Ayah>, int>(
  (ref, surah) => ref.watch(quranRepositoryProvider).ayahs(surah),
);

final bismillahProvider = FutureProvider<String?>(
  (ref) => ref.watch(quranRepositoryProvider).bismillah(),
);

/// Edition-aware reader data. Existing consumers of the original providers
/// remain on the built-in Uthmani edition.
final surahAyahsForEditionProvider = FutureProvider.family<
    List<Ayah>,
    ({int surah, String editionId})
>(
  (ref, key) => ref
      .watch(quranRepositoryProvider)
      .ayahsForEdition(key.surah, key.editionId),
);

final bismillahForEditionProvider = FutureProvider.family<String?, String>(
  (ref, editionId) => ref
      .watch(quranRepositoryProvider)
      .bismillahForEdition(editionId),
);

final indopakEditionInstalledProvider = FutureProvider<bool>((ref) async {
  final repository = ref.watch(quranRepositoryProvider);
  final database = ref.watch(databaseProvider);
  final editionInstalled = await repository.isEditionInstalled(
    'qf_indopak_nastaleeq_1',
  );
  if (!editionInstalled) return false;
  return IndopakFontDownloadService(database: database).isInstalled();
});

final indopakFontInstalledProvider = FutureProvider<bool>(
  (ref) => IndopakFontDownloadService(
    database: ref.watch(databaseProvider),
  ).isInstalled(),
);

final indopakTextSyncedAtProvider = FutureProvider<DateTime?>((ref) async {
  final rows = await ref.watch(databaseProvider).query(
    'content_version',
    columns: ['retrieved_on'],
    where: 'id = ? AND installed = 1',
    whereArgs: ['qf_indopak_text_quran_core_1'],
    limit: 1,
  );
  if (rows.isEmpty) return null;
  final value = rows.single['retrieved_on'];
  return value is String ? DateTime.tryParse(value) : null;
});
