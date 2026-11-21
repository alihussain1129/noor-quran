import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/content/content_providers.dart';
import 'bookmark_repository.dart';

export 'bookmark_repository.dart' show Bookmark;

final bookmarkRepositoryProvider = Provider<BookmarkRepository>(
  (ref) => BookmarkRepository(ref.watch(databaseProvider)),
);

/// Invalidate after add/remove to refresh.
final bookmarksProvider = FutureProvider<List<Bookmark>>(
  (ref) => ref.watch(bookmarkRepositoryProvider).all(),
);
