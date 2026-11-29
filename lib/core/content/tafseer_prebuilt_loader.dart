import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'quran_installer.dart' show LicenceNotCleared;
import 'tafseer_prebuilt_opener.dart';

/// External ADB import location. A reviewed, licensed build may also use
/// the bundled APK asset; the provider prefers that asset when available.
const tafseerPrebuiltImportDirPath =
    '/storage/emulated/0/Android/data/com.noor.noor/files/tafseer_prebuilt_import';

const saadiPrebuiltSourceId = 'quranenc_urdu_saadi_ur';
const saadiPrebuiltFileName = 'quranenc_urdu_saadi_ur.db';

/// Returns the opened prebuilt database, or null for any reason it cannot be
/// used: no file, licence not cleared, or bytes that do not match the
/// manifest. Never throws. When the licence is not cleared, an older copy in
/// [databasesPath] is deleted so no content stays behind.
Future<PrebuiltOpenResult?> loadPrebuiltTafseer({
  required DatabaseFactory factory,
  required DatabaseExecutor appDb,
  required Directory importDir,
  required String databasesPath,
  required String sourceId,
  required String fileName,
}) async {
  final src = File(p.join(importDir.path, fileName));
  final dest = p.join(databasesPath, 'prebuilt_$fileName');
  try {
    if (!src.existsSync()) return null;
    return await openLicensedPrebuiltTafseerDb(
      factory: factory,
      appDb: appDb,
      sourceDb: src,
      expectedSourceId: sourceId,
      destPath: dest,
    );
  } on LicenceNotCleared {
    try {
      final f = File(dest);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
    return null;
  } catch (e) {
    debugPrint('Prebuilt tafseer not used: $e');
    return null;
  }
}
