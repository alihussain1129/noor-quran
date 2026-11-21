import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/content/content_providers.dart';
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
  await TranslationInstaller.installBundled(
    db,
    rootBundle,
    allowUncleared: !kReleaseMode,
  );
  return ref.watch(translationRepositoryProvider).packs();
});

final translationSurahProvider =
    FutureProvider.family<Map<int, String>, ({String pack, int surah})>(
      (ref, key) => ref
          .watch(translationRepositoryProvider)
          .surahTexts(key.pack, key.surah),
    );
