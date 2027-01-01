import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/content_models.dart';
import 'package:noor/core/content/content_registry_repository.dart';
import 'package:noor/core/content/font_registry.dart';
import 'package:noor/core/content/registry_seed.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  Future<Database> open() =>
      AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);

  test('font is registered as pending and cannot be bundled yet', () async {
    final db = await open();
    await seedContentRegistry(db);
    await seedFontRegistry(db);
    final entries = await ContentRegistryRepository(db).entries();
    final font = entries.firstWhere(
      (e) => e.source.id == qfIndopakFontSourceId,
    );

    expect(entries.map((e) => e.source.id), contains(qfIndopakFontSourceId));
    expect(font.licence?.status, VerificationStatus.licencePending);
    expect(font.licence?.redistributionAllowed, isNull);
    expect(font.licence?.offlineStorageAllowed, isNull);
    expect(font.canBundle, isFalse);
    await db.close();
  });

  test('seeding twice is safe and keeps a later review', () async {
    final db = await open();
    await seedFontRegistry(db);
    await db.update(
      'content_licence',
      {'verification_status': 'verified'},
      where: 'id = ?',
      whereArgs: ['lic_$qfIndopakFontSourceId'],
    );
    await seedFontRegistry(db);

    final rows = await db.query(
      'content_licence',
      where: 'id = ?',
      whereArgs: ['lic_$qfIndopakFontSourceId'],
    );
    expect(rows, hasLength(1));
    expect(rows.first['verification_status'], 'verified');

    final ver = await db.query(
      'content_version',
      where: 'id = ?',
      whereArgs: [qfIndopakFontVersionId],
    );
    expect(ver.first['checksum_sha256'], qfIndopakFontSha256);
    expect(ver.first['installed'], 0);
    await db.close();
  });
}
