import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../../core/content/content_providers.dart';
import 'hadeeth_installer.dart';
import 'hadeeth_store.dart';
import 'hadith_user_state.dart';

const hadeethDbFileName = 'hadeethenc.db';
const hadeethCollectionKey = 'hadeethenc';

/// Null when no HadeethEnc database is installed (or it is not valid).
/// What it shows is decided by the content registry, not by a flag inside the
/// file: nothing is shown unless the registry clears it (or, in debug builds,
/// it was installed through the installer for personal testing).
final hadeethStoreProvider = FutureProvider<HadeethStore?>((ref) async {
  final db = ref.watch(databaseProvider);
  final path = p.join(await getDatabasesPath(), hadeethDbFileName);
  final cleared = await HadeethInstaller.isCleared(
    db,
    allowUncleared: !kReleaseMode,
  );
  final store = await HadeethStore.open(path, cleared: cleared);
  if (store != null) {
    ref.onDispose(store.close);
  }
  return store;
});

/// Bookmarks and last-read position for HadeethEnc, kept in app preferences.
final hadeethUserStateProvider = FutureProvider<HadithUserState>(
  (ref) => HadithUserState.open(hadeethCollectionKey),
);
