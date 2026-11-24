import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'hadeeth_store.dart';
import 'hadith_user_state.dart';

const hadeethDbFileName = 'hadeethenc.db';
const hadeethCollectionKey = 'hadeethenc';

/// Null when no HadeethEnc database is installed (or it is not valid).
final hadeethStoreProvider = FutureProvider<HadeethStore?>((ref) async {
  final path = p.join(await getDatabasesPath(), hadeethDbFileName);
  final store = await HadeethStore.open(path);
  if (store != null) {
    ref.onDispose(store.close);
  }
  return store;
});

/// Bookmarks and last-read position for HadeethEnc, kept in app preferences.
final hadeethUserStateProvider = FutureProvider<HadithUserState>(
  (ref) => HadithUserState.open(hadeethCollectionKey),
);
