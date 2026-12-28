import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../database/migration_v8.dart';
import 'tafseer_blocks_pack_file.dart';
import 'tafseer_blocks_writer.dart';

/// PRAGMA user_version of a prebuilt tafseer database. Independent of
/// noor.db's migration number.
const prebuiltTafseerSchemaVersion = 1;

/// Number of ayat in each of the 114 surahs (total 6,236).
const surahAyahCounts = <int>[
  7, 286, 200, 176, 120, 165, 206, 75, 129, 109, //
  123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
  112, 78, 118, 64, 77, 227, 93, 88, 69, 60,
  34, 30, 73, 54, 45, 83, 182, 88, 75, 85,
  54, 53, 89, 59, 37, 35, 38, 29, 18, 45,
  60, 49, 62, 55, 78, 96, 29, 22, 24, 13,
  14, 11, 11, 18, 12, 12, 30, 52, 52, 44,
  28, 28, 20, 56, 40, 31, 50, 40, 46, 42,
  29, 19, 36, 25, 22, 17, 19, 26, 30, 20,
  15, 21, 11, 8, 8, 19, 5, 8, 8, 11,
  11, 8, 3, 9, 5, 4, 7, 3, 6, 3,
  5, 4, 5, 6,
];

/// Thrown when the source is refused. Nothing is written to disk.
class PrebuiltBuildException implements Exception {
  PrebuiltBuildException(this.problems);
  final List<String> problems;

  @override
  String toString() =>
      'Prebuilt tafseer build refused:\n'
      '${problems.map((e) => '  - $e').join('\n')}';
}

class PrebuiltBuildReport {
  const PrebuiltBuildReport({
    required this.packId,
    required this.sourceId,
    required this.schemaVersion,
    required this.blockCount,
    required this.emptyTextBlocks,
    required this.uncoveredAyahCount,
    required this.sourceFileSha256,
    required this.dbSha256,
    required this.dbBytes,
    required this.dbPath,
  });

  final String packId;
  final String sourceId;
  final int schemaVersion;
  final int blockCount;
  final int emptyTextBlocks;
  final int uncoveredAyahCount;
  final String sourceFileSha256;
  final String dbSha256;
  final int dbBytes;
  final String dbPath;

  /// No timestamps, so the manifest is stable for the same inputs.
  Map<String, Object?> toJson() => {
    'packId': packId,
    'sourceId': sourceId,
    'schemaVersion': schemaVersion,
    'blockCount': blockCount,
    'emptyTextBlocks': emptyTextBlocks,
    'uncoveredAyahCount': uncoveredAyahCount,
    'sourceFileSha256': sourceFileSha256,
    'dbSha256': dbSha256,
    'dbBytes': dbBytes,
    'integrityCheck': 'ok',
  };
}

final _hex64 = RegExp(r'^[0-9a-f]{64}/// Builds a prebuilt tafseer database from a blocks pack file.
///
/// Refuses the whole source (listing every problem) rather than skipping
/// anything. Builds into `<outPath>.tmp` and renames only after every check
/// passes, so a failed build never touches an existing [outPath]. Block text
/// is stored exactly as the source gave it.
Future<PrebuiltBuildReport> buildPrebuiltTafseerDb({
  required DatabaseFactory factory,
  required File source,
  required String outPath,
  int? expectedBlockCount,
  String? expectedSourceId,
  bool requireFullCoverage = true,
}) async {
  // sqflite_common_ffi resolves relative paths against its own folder, so
  // the temp file and the final rename must use an absolute path.
  outPath = File(outPath).absolute.path;
  final bytes = await source.readAsBytes();
  final sourceSha = sha256.convert(bytes).toString();

  final TafseerBlocksPack pack;
  try {
    pack = parseTafseerBlocksPack(utf8.decode(bytes));
  } on FormatException catch (e) {
    throw PrebuiltBuildException(['Pack rejected: ${e.message}']);
  }

  final problems = <String>[];
  if (expectedSourceId != null && pack.sourceId != expectedSourceId) {
    problems.add(
      'sourceId "${pack.sourceId}" is not the expected "$expectedSourceId"',
    );
  }
  if (expectedBlockCount != null && pack.blocks.length != expectedBlockCount) {
    problems.add(
      'expected $expectedBlockCount blocks but the pack has '
      '${pack.blocks.length}',
    );
  }
  final sha = pack.rawSha256;
  if (sha != null && !_hex64.hasMatch(sha)) {
    problems.add('rawSha256 is not a 64-character lowercase hex string');
  }

  final covered = [
    for (final n in surahAyahCounts) List<bool>.filled(n + 1, false),
  ];
  var emptyText = 0;
  for (final b in pack.blocks) {
    final max = surahAyahCounts[b.surah - 1];
    if (b.ayahEnd > max) {
      problems.add(
        'block ${b.id}: ayah range ${b.ayahStart}-${b.ayahEnd} exceeds '
        'surah ${b.surah} ($max ayat)',
      );
      continue;
    }
    if (b.ayahStart == 0 && b.ayahEnd != 0) {
      problems.add('block ${b.id}: ayahStart is 0 but ayahEnd is ${b.ayahEnd}');
      continue;
    }
    if (!b.hasText) emptyText++;
    if (b.hasText && b.ayahStart >= 1) {
      for (var a = b.ayahStart; a <= b.ayahEnd; a++) {
        covered[b.surah - 1][a] = true;
      }
    }
  }
  final uncovered = <String>[];
  for (var s = 0; s < covered.length; s++) {
    for (var a = 1; a < covered[s].length; a++) {
      if (!covered[s][a]) uncovered.add('${s + 1}:$a');
    }
  }
  if (requireFullCoverage && uncovered.isNotEmpty) {
    final shown = uncovered.take(50).join(', ');
    problems.add(
      '${uncovered.length} ayat have no tafseer text: $shown'
      '${uncovered.length > 50 ? ', ...' : ''}',
    );
  }
  if (problems.isNotEmpty) throw PrebuiltBuildException(problems);

  final tmp = '$outPath.tmp';
  for (final suffix in ['', '-journal', '-wal', '-shm']) {
    final f = File('$tmp$suffix');
    if (f.existsSync()) f.deleteSync();
  }
  Directory(File(outPath).parent.path).createSync(recursive: true);

  final db = await factory.openDatabase(
    tmp,
    options: OpenDatabaseOptions(
      singleInstance: false,
      version: prebuiltTafseerSchemaVersion,
      onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
      onCreate: (d, v) => migrationV8(d),
    ),
  );
  try {
    await db.transaction((txn) => writeTafseerBlocksPack(txn, pack));
    await db.execute('VACUUM');

    final bad = <String>[];
    final integrity = await db.rawQuery('PRAGMA integrity_check');
    if (integrity.length != 1 || integrity.first.values.first != 'ok') {
      bad.add('integrity_check failed: $integrity');
    }
    final fk = await db.rawQuery('PRAGMA foreign_key_check');
    if (fk.isNotEmpty) bad.add('foreign_key_check found ${fk.length} problems');
    final version = _firstIntValue(
      await db.rawQuery('PRAGMA user_version'),
    );
    if (version != prebuiltTafseerSchemaVersion) {
      bad.add('user_version is $version');
    }
    final packs = _firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM tafseer_block_pack'),
    );
    final rows = _firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM tafseer_block'),
    );
    if (packs != 1) bad.add('expected 1 pack row, found $packs');
    if (rows != pack.blocks.length) {
      bad.add('expected ${pack.blocks.length} block rows, found $rows');
    }
    final declared = _firstIntValue(
      await db.rawQuery('SELECT block_count FROM tafseer_block_pack'),
    );
    if (declared != pack.blocks.length) {
      bad.add('pack row block_count is $declared');
    }
    final idx = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index' "
      "AND name = 'idx_tafseer_block_lookup'",
    );
    if (idx.isEmpty) bad.add('idx_tafseer_block_lookup is missing');
    final order = [
      for (final r in await db.rawQuery(
        'SELECT block_id FROM tafseer_block ORDER BY pos',
      ))
        r['block_id']! as int,
    ];
    final wanted = [for (final b in pack.blocks) b.id];
    var sameOrder = order.length == wanted.length;
    for (var i = 0; sameOrder && i < order.length; i++) {
      sameOrder = order[i] == wanted[i];
    }
    if (!sameOrder) bad.add('block order differs from the source');
    if (bad.isNotEmpty) throw PrebuiltBuildException(bad);
  } catch (_) {
    await db.close();
    for (final suffix in ['', '-journal', '-wal', '-shm']) {
      final f = File('$tmp$suffix');
      if (f.existsSync()) f.deleteSync();
    }
    rethrow;
  }
  await db.close();

  File(tmp).renameSync(outPath);
  final outBytes = await File(outPath).readAsBytes();
  final report = PrebuiltBuildReport(
    packId: pack.id,
    sourceId: pack.sourceId,
    schemaVersion: prebuiltTafseerSchemaVersion,
    blockCount: pack.blocks.length,
    emptyTextBlocks: emptyText,
    uncoveredAyahCount: uncovered.length,
    sourceFileSha256: sourceSha,
    dbSha256: sha256.convert(outBytes).toString(),
    dbBytes: outBytes.length,
    dbPath: outPath,
  );
  File('$outPath.manifest.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(report.toJson())}\n',
  );
  return report;
}
);

int? _firstIntValue(List<Map<String, Object?>> rows) {
  if (rows.isEmpty || rows.first.isEmpty) return null;
  final value = rows.first.values.first;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value');
}

/// Builds a prebuilt tafseer database from a blocks pack file.
///
/// Refuses the whole source (listing every problem) rather than skipping
/// anything. Builds into `<outPath>.tmp` and renames only after every check
/// passes, so a failed build never touches an existing [outPath]. Block text
/// is stored exactly as the source gave it.
Future<PrebuiltBuildReport> buildPrebuiltTafseerDb({
  required DatabaseFactory factory,
  required File source,
  required String outPath,
  int? expectedBlockCount,
  String? expectedSourceId,
  bool requireFullCoverage = true,
}) async {
  // sqflite_common_ffi resolves relative paths against its own folder, so
  // the temp file and the final rename must use an absolute path.
  outPath = File(outPath).absolute.path;
  final bytes = await source.readAsBytes();
  final sourceSha = sha256.convert(bytes).toString();

  final TafseerBlocksPack pack;
  try {
    pack = parseTafseerBlocksPack(utf8.decode(bytes));
  } on FormatException catch (e) {
    throw PrebuiltBuildException(['Pack rejected: ${e.message}']);
  }

  final problems = <String>[];
  if (expectedSourceId != null && pack.sourceId != expectedSourceId) {
    problems.add(
      'sourceId "${pack.sourceId}" is not the expected "$expectedSourceId"',
    );
  }
  if (expectedBlockCount != null && pack.blocks.length != expectedBlockCount) {
    problems.add(
      'expected $expectedBlockCount blocks but the pack has '
      '${pack.blocks.length}',
    );
  }
  final sha = pack.rawSha256;
  if (sha != null && !_hex64.hasMatch(sha)) {
    problems.add('rawSha256 is not a 64-character lowercase hex string');
  }

  final covered = [
    for (final n in surahAyahCounts) List<bool>.filled(n + 1, false),
  ];
  var emptyText = 0;
  for (final b in pack.blocks) {
    final max = surahAyahCounts[b.surah - 1];
    if (b.ayahEnd > max) {
      problems.add(
        'block ${b.id}: ayah range ${b.ayahStart}-${b.ayahEnd} exceeds '
        'surah ${b.surah} ($max ayat)',
      );
      continue;
    }
    if (b.ayahStart == 0 && b.ayahEnd != 0) {
      problems.add('block ${b.id}: ayahStart is 0 but ayahEnd is ${b.ayahEnd}');
      continue;
    }
    if (!b.hasText) emptyText++;
    if (b.hasText && b.ayahStart >= 1) {
      for (var a = b.ayahStart; a <= b.ayahEnd; a++) {
        covered[b.surah - 1][a] = true;
      }
    }
  }
  final uncovered = <String>[];
  for (var s = 0; s < covered.length; s++) {
    for (var a = 1; a < covered[s].length; a++) {
      if (!covered[s][a]) uncovered.add('${s + 1}:$a');
    }
  }
  if (requireFullCoverage && uncovered.isNotEmpty) {
    final shown = uncovered.take(50).join(', ');
    problems.add(
      '${uncovered.length} ayat have no tafseer text: $shown'
      '${uncovered.length > 50 ? ', ...' : ''}',
    );
  }
  if (problems.isNotEmpty) throw PrebuiltBuildException(problems);

  final tmp = '$outPath.tmp';
  for (final suffix in ['', '-journal', '-wal', '-shm']) {
    final f = File('$tmp$suffix');
    if (f.existsSync()) f.deleteSync();
  }
  Directory(File(outPath).parent.path).createSync(recursive: true);

  final db = await factory.openDatabase(
    tmp,
    options: OpenDatabaseOptions(
      singleInstance: false,
      version: prebuiltTafseerSchemaVersion,
      onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
      onCreate: (d, v) => migrationV8(d),
    ),
  );
  try {
    await db.transaction((txn) => writeTafseerBlocksPack(txn, pack));
    await db.execute('VACUUM');

    final bad = <String>[];
    final integrity = await db.rawQuery('PRAGMA integrity_check');
    if (integrity.length != 1 || integrity.first.values.first != 'ok') {
      bad.add('integrity_check failed: $integrity');
    }
    final fk = await db.rawQuery('PRAGMA foreign_key_check');
    if (fk.isNotEmpty) bad.add('foreign_key_check found ${fk.length} problems');
    final version = _firstIntValue(
      await db.rawQuery('PRAGMA user_version'),
    );
    if (version != prebuiltTafseerSchemaVersion) {
      bad.add('user_version is $version');
    }
    final packs = _firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM tafseer_block_pack'),
    );
    final rows = _firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM tafseer_block'),
    );
    if (packs != 1) bad.add('expected 1 pack row, found $packs');
    if (rows != pack.blocks.length) {
      bad.add('expected ${pack.blocks.length} block rows, found $rows');
    }
    final declared = _firstIntValue(
      await db.rawQuery('SELECT block_count FROM tafseer_block_pack'),
    );
    if (declared != pack.blocks.length) {
      bad.add('pack row block_count is $declared');
    }
    final idx = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index' "
      "AND name = 'idx_tafseer_block_lookup'",
    );
    if (idx.isEmpty) bad.add('idx_tafseer_block_lookup is missing');
    final order = [
      for (final r in await db.rawQuery(
        'SELECT block_id FROM tafseer_block ORDER BY pos',
      ))
        r['block_id']! as int,
    ];
    final wanted = [for (final b in pack.blocks) b.id];
    var sameOrder = order.length == wanted.length;
    for (var i = 0; sameOrder && i < order.length; i++) {
      sameOrder = order[i] == wanted[i];
    }
    if (!sameOrder) bad.add('block order differs from the source');
    if (bad.isNotEmpty) throw PrebuiltBuildException(bad);
  } catch (_) {
    await db.close();
    for (final suffix in ['', '-journal', '-wal', '-shm']) {
      final f = File('$tmp$suffix');
      if (f.existsSync()) f.deleteSync();
    }
    rethrow;
  }
  await db.close();

  File(tmp).renameSync(outPath);
  final outBytes = await File(outPath).readAsBytes();
  final report = PrebuiltBuildReport(
    packId: pack.id,
    sourceId: pack.sourceId,
    schemaVersion: prebuiltTafseerSchemaVersion,
    blockCount: pack.blocks.length,
    emptyTextBlocks: emptyText,
    uncoveredAyahCount: uncovered.length,
    sourceFileSha256: sourceSha,
    dbSha256: sha256.convert(outBytes).toString(),
    dbBytes: outBytes.length,
    dbPath: outPath,
  );
  File('$outPath.manifest.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(report.toJson())}\n',
  );
  return report;
}
