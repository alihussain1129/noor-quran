import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Where a prebuilt database and its manifest may be bundled in the APK.
/// The folder holds only a .gitkeep unless the owner review is complete.
const tafseerPrebuiltAssetDir = 'assets/prebuilt_tafseer/';

typedef AssetBytesLoader = Future<ByteData> Function(String key);

/// Copies the bundled database and its manifest into [stagingDir] and returns
/// that folder, or null when they are not in the APK (or cannot be copied).
/// This only moves bytes. The licence gate and the checksum check still run
/// when the folder is passed to loadPrebuiltTafseer. Never throws.
Future<Directory?> stageBundledPrebuiltTafseer({
  required Directory stagingDir,
  required String fileName,
  AssetBytesLoader? loadAsset,
}) async {
  final load = loadAsset ?? rootBundle.load;
  try {
    final db = await load('$tafseerPrebuiltAssetDir$fileName');
    final manifest = await load(
      '$tafseerPrebuiltAssetDir$fileName.manifest.json',
    );
    await stagingDir.create(recursive: true);
    Uint8List bytes(ByteData d) =>
        d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
    await File(p.join(stagingDir.path, fileName))
        .writeAsBytes(bytes(db), flush: true);
    await File(p.join(stagingDir.path, '$fileName.manifest.json'))
        .writeAsBytes(bytes(manifest), flush: true);
    return stagingDir;
  } catch (_) {
    return null;
  }
}
