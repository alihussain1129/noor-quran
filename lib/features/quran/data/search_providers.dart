import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/content/content_providers.dart';
import 'search_repository.dart';

export 'search_repository.dart' show SearchHit, SearchResults;

final searchRepositoryProvider = Provider<SearchRepository>(
  (ref) => SearchRepository(ref.watch(databaseProvider)),
);

final searchIndexProvider = FutureProvider<void>(
  (ref) => ref.watch(searchRepositoryProvider).ensureIndex(),
);

final searchResultsProvider = FutureProvider.autoDispose
    .family<SearchResults, String>((ref, query) async {
      await ref.watch(searchIndexProvider.future);
      return ref.watch(searchRepositoryProvider).search(query);
    });
