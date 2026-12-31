import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/content/content_providers.dart';
import 'duas_repository.dart';

export 'duas_repository.dart' show DuaCategory, DuaEntry, DuaPack;

final duasRepositoryProvider = Provider<DuasRepository>(
  (ref) => DuasRepository(ref.watch(databaseProvider)),
);

final duaPacksProvider = FutureProvider<List<DuaPack>>(
  (ref) => ref.watch(duasRepositoryProvider).packs(),
);

final duaCategoriesProvider = FutureProvider<List<DuaCategory>>(
  (ref) => ref.watch(duasRepositoryProvider).categories(),
);

final duaEntriesProvider = FutureProvider.family<List<DuaEntry>, String>(
  (ref, category) => ref.watch(duasRepositoryProvider).entries(category),
);

final duaEntryProvider =
    FutureProvider.family<DuaEntry?, ({String pack, String entry})>(
      (ref, key) =>
          ref.watch(duasRepositoryProvider).entry(key.pack, key.entry),
    );

final duaSearchProvider = FutureProvider.family<List<DuaEntry>, String>(
  (ref, query) => ref.watch(duasRepositoryProvider).search(query),
);
