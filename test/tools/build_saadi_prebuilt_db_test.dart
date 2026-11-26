import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/tafseer_prebuilt_builder.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Development tool, not a test. Builds the prebuilt Sa'di database into
/// build/ (never into assets/):
///   BUILD_TAFSEER_DB=1 flutter test test/tools/build_saadi_prebuilt_db_test.dart
void main() {
  sqfliteFfiInit();
  final enabled = Platform.environment['BUILD_TAFSEER_DB'] == '1';

  test(
    'build the prebuilt Sa\'di database',
    () async {
      final report = await buildPrebuiltTafseerDb(
        factory: databaseFactoryFfi,
        source: File('tools/content_sources/tafseer/quranenc_urdu_saadi.json'),
        outPath: 'build/tafseer_prebuilt/quranenc_urdu_saadi_ur.db',
        expectedBlockCount: 7150,
        expectedSourceId: 'quranenc_urdu_saadi_ur',
      );
      // ignore: avoid_print
      print(const JsonEncoder.withIndent('  ').convert(report.toJson()));
    },
    skip: enabled ? false : 'set BUILD_TAFSEER_DB=1 to build',
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
