import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/backup/backup_archive.dart' show NoorBackupException;
import 'package:noor/core/backup/noor_backup_service.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('noor-prune-test-');
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<void> make(List<String> names) async {
    for (final n in names) {
      await Directory(p.join(root.path, n, 'databases'))
          .create(recursive: true);
    }
  }

  List<String> left() =>
      root.listSync().map((e) => p.basename(e.path)).toList()..sort();

  test('keeps the newest two', () async {
    await make([
      '2026-01-01T00-00-00Z',
      '2026-02-01T00-00-00Z',
      '2026-03-01T00-00-00Z',
      '2026-04-01T00-00-00Z',
    ]);
    final removed = await NoorBackupService.pruneRecoverySnapshots(root);
    expect(removed, 2);
    expect(left(), ['2026-03-01T00-00-00Z', '2026-04-01T00-00-00Z']);
  });

  test('does nothing when at or below the limit', () async {
    await make(['2026-01-01T00-00-00Z', '2026-02-01T00-00-00Z']);
    expect(await NoorBackupService.pruneRecoverySnapshots(root), 0);
    expect(left().length, 2);
  });

  test('missing folder is fine', () async {
    final gone = Directory(p.join(root.path, 'nope'));
    expect(await NoorBackupService.pruneRecoverySnapshots(gone), 0);
  });

  test('never deletes the protected snapshot', () async {
    await make(['a', 'b', 'c']);
    final protect = p.join(root.path, 'a');
    await NoorBackupService.pruneRecoverySnapshots(
      root,
      keep: 1,
      protectPath: protect,
    );
    expect(left(), contains('a'));
    expect(left(), contains('c'));
  });
  test('recovery database names require the main database and safe unique names', () {
    expect(
      () => NoorBackupService.validateRecoveryDatabaseNames([
        'noor.db',
        'bookmarks.db',
      ]),
      returnsNormally,
    );
    expect(
      () => NoorBackupService.validateRecoveryDatabaseNames(['bookmarks.db']),
      throwsA(isA<NoorBackupException>()),
    );
    expect(
      () => NoorBackupService.validateRecoveryDatabaseNames([
        'noor.db',
        '../outside.db',
      ]),
      throwsA(isA<NoorBackupException>()),
    );
    expect(
      () => NoorBackupService.validateRecoveryDatabaseNames([
        'noor.db',
        'bookmarks.db',
        'bookmarks.db',
      ]),
      throwsA(isA<NoorBackupException>()),
    );
  });

}
