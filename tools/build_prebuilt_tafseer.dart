import 'dart:convert';
import 'dart:io';

import 'package:noor/core/content/tafseer_prebuilt_builder.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> main() async {
  sqfliteFfiInit();

  const sourceId = 'quranenc_urdu_saadi_ur';
  const blockCount = 7150;
  const sourcePath = 'tools/content_sources/tafseer/quranenc_urdu_saadi.json';
  const outputPath = 'build/tafseer_prebuilt/quranenc_urdu_saadi_ur.db';

  final report = await buildPrebuiltTafseerDb(
    factory: databaseFactoryFfi,
    source: File(sourcePath),
    outPath: outputPath,
    expectedBlockCount: blockCount,
    expectedSourceId: sourceId,
    requireFullCoverage: true,
  );

  stdout.writeln(const JsonEncoder.withIndent('  ').convert(report.toJson()));
  stdout.writeln('Prebuilt Tafseer database created: ${report.dbBytes} bytes');
}
