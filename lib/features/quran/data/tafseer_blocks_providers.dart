import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/content/content_providers.dart';
import 'tafseer_blocks_repository.dart';

export 'tafseer_blocks_repository.dart'
    show TafseerBlock, TafseerBlocksPackInfo;

final tafseerBlocksRepositoryProvider = Provider<TafseerBlocksRepository>(
  (ref) => TafseerBlocksRepository(ref.watch(databaseProvider)),
);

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
