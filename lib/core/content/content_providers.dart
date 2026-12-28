import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import 'content_models.dart';
import 'content_registry_repository.dart';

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
