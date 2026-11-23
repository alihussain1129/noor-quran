import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'hadith_store.dart';

const hadithDbFileName = 'hadith.db';

/// Null when no Hadith database file is installed (or it is not valid).
final hadithStoreProvider = FutureProvider<HadithStore?>((ref) async {
  final path = p.join(await getDatabasesPath(), hadithDbFileName);
  final store = await HadithStore.open(path);
  if (store != null) {
    ref.onDispose(store.close);
  }
  return store;
});
