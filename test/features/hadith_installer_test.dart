import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadith_installer.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('noor-hi-'));
  tearDown(() async => dir.delete(recursive: true));

  Future<Uint8List?> asset(String _) async => Uint8List.fromList([1, 2, 3]);

  test('installs when missing and validation passes', () async {
    final r = await installBundledHadithIfMissing(
      databasesPath: dir.path,
      loadAsset: asset,
      validate: (_) async => null,
    );
    expect(r.outcome, HadithInstallOutcome.installed);
    expect(File(p.join(dir.path, 'hadith.db')).readAsBytesSync(), [1, 2, 3]);
    expect(
      File(p.join(dir.path, 'hadith.db.installing')).existsSync(),
      isFalse,
    );
  });

  test('never replaces an existing database', () async {
    File(p.join(dir.path, 'hadith.db')).writeAsBytesSync([9]);
    final r = await installBundledHadithIfMissing(
      databasesPath: dir.path,
      loadAsset: asset,
      validate: (_) async => null,
    );
    expect(r.outcome, HadithInstallOutcome.alreadyPresent);
    expect(File(p.join(dir.path, 'hadith.db')).readAsBytesSync(), [9]);
  });

  test('rejected file leaves nothing behind', () async {
    final r = await installBundledHadithIfMissing(
      databasesPath: dir.path,
      loadAsset: asset,
      validate: (_) async => 'not owner-confirmed',
    );
    expect(r.outcome, HadithInstallOutcome.rejected);
    expect(dir.listSync(), isEmpty);
  });

  test('missing asset reports notBundled', () async {
    final r = await installBundledHadithIfMissing(
      databasesPath: dir.path,
      loadAsset: (_) async => null,
      validate: (_) async => null,
    );
    expect(r.outcome, HadithInstallOutcome.notBundled);
  });

  test('stale temp file from a crash is cleaned', () async {
    File(p.join(dir.path, 'hadith.db.installing')).writeAsBytesSync([7]);
    await installBundledHadithIfMissing(
      databasesPath: dir.path,
      loadAsset: (_) async => null,
    );
    expect(
      File(p.join(dir.path, 'hadith.db.installing')).existsSync(),
      isFalse,
    );
  });
}
