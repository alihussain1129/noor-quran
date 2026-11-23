import 'hadith_db_source.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'hadith_library.dart';

/// Where the licensed hadith file is bundled. The file does not exist until
/// the owner adds one; until then there is simply no hadith.
const hadithAssetPath = 'assets/hadith/hadith.json';

/// Null when no valid hadith file is bundled. Never throws.
Future<HadithLibrary?> loadBundledHadith({AssetBundle? bundle}) async {
  try {
    final raw = await (bundle ?? rootBundle).loadString(hadithAssetPath);
    return HadithLibrary.parse(raw);
  } catch (_) {
    return null;
  }
}

final hadithLibraryProvider = FutureProvider<HadithLibrary?>(
  (ref) => loadHadithLibrary(),
);

/// The verified database when it is production-eligible (never a fixture or
/// candidate), otherwise the bundled JSON as before.
Future<HadithLibrary?> loadHadithLibrary({AssetBundle? bundle}) async {
  final db = await loadProductionHadithFromDb();
  if (db != null) return db;
  return loadBundledHadith(bundle: bundle);
}
