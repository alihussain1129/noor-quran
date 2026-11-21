import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/content/content_providers.dart';
import 'tafseer_repository.dart';

export 'tafseer_repository.dart' show TafseerEntry, TafseerPack;

final tafseerRepositoryProvider = Provider<TafseerRepository>(
  (ref) => TafseerRepository(ref.watch(databaseProvider)),
);

final tafseerPacksProvider = FutureProvider<List<TafseerPack>>(
  (ref) => ref.watch(tafseerRepositoryProvider).packs(),
);

final tafseerEntryProvider =
    FutureProvider.family<TafseerEntry?, ({String pack, int surah, int ayah})>(
      (ref, key) => ref
          .watch(tafseerRepositoryProvider)
          .entry(key.pack, key.surah, key.ayah),
    );
