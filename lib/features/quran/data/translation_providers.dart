import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/content/bundled_content.dart'
    show applyBundledOwnerReviews;
import '../../../core/content/content_providers.dart';
import '../../../core/content/quranenc_installer.dart';
import '../../../core/content/translation_installer.dart';
import 'translation_repository.dart';

export 'translation_repository.dart' show TranslationPack;

final translationRepositoryProvider = Provider<TranslationRepository>(
  (ref) => TranslationRepository(ref.watch(databaseProvider)),
);

/// Installs bundled packs, then lists what is installed. Uncleared packs are
/// installed only outside release builds; a release build refuses them unless
/// the registry holds a verified licence.
final translationPacksProvider = FutureProvider<List<TranslationPack>>((
  ref,
) async {
  final db = ref.watch(databaseProvider);
  // Owner reviews first, so a reviewed pack is cleared before it is checked.
  try {
    await applyBundledOwnerReviews(db);
  } catch (e) {
    debugPrint('Owner reviews not applied: $e');
  }
  await TranslationInstaller.installBundled(
    db,
    rootBundle,
    allowUncleared: true,
  );
  await QuranEncInstaller.installBundled(db, rootBundle, allowUncleared: true);
  return ref.watch(translationRepositoryProvider).packs();
});

final translationSurahProvider =
    FutureProvider.family<Map<int, String>, ({String pack, int surah})>(
      (ref, key) => ref
          .watch(translationRepositoryProvider)
          .surahTexts(key.pack, key.surah),
    );

/// Footnotes of one surah for a QuranEnc pack (ayah -> footnotes text).
final translationFootnotesProvider =
    FutureProvider.family<Map<int, String>, ({String pack, int surah})>((
      ref,
      key,
    ) async {
      final db = ref.watch(databaseProvider);
      final rows = await db.query(
        'translation_text',
        columns: ['ayah', 'footnotes'],
        where: 'pack_id = ? AND surah = ? AND footnotes IS NOT NULL',
        whereArgs: [key.pack, key.surah],
      );
      return {for (final r in rows) r['ayah'] as int: r['footnotes'] as String};
    });

/// The credit line QuranEnc's terms ask for: title, version and source.
final translationCreditProvider = FutureProvider.family<String?, String>((
  ref,
  packId,
) async {
  final db = ref.watch(databaseProvider);
  final rows = await db.query(
    'translation_pack',
    columns: ['title', 'publisher', 'edition'],
    where: 'id = ?',
    whereArgs: [packId],
    limit: 1,
  );
  if (rows.isEmpty) return null;
  final r = rows.first;
  return [
    r['title'],
    r['edition'],
    r['publisher'],
  ].where((v) => v != null && '$v'.isNotEmpty).join(' · ');
});
