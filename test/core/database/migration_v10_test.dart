import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/core/database/app_migrations.dart';
import 'package:noor/core/database/migration.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  test('v10 revokes only the three unsupported QuranEnc approvals', () async {
    final dir = Directory.systemTemp.createTempSync('noor_mig10');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/test.db';

    final beforeV10 = appMigrations.where((m) => m.version <= 9).toList();

    var db = await AppDatabase.open(
      factory: factory,
      path: path,
      migrations: beforeV10,
    );

    const sources = [
      'quranenc_urdu_saadi_ur',
      'quranenc_urdu_junagarhi',
      'quranenc_english_saheeh',
      'tanzil',
    ];

    for (final source in sources) {
      await db.insert('content_source', {
        'id': source,
        'name': source,
        'category': source == 'tanzil' ? 'quran_text' : 'tafseer',
      });
      await db.insert('content_licence', {
        'id': 'lic_$source',
        'source_id': source,
        'licence_name': 'Old review',
        'redistribution_allowed': 1,
        'offline_storage_allowed': 1,
        'verification_status': 'verified',
        'verified_on': '2026-11-25',
        'notes': 'Old approval',
      });
    }

    await db.execute('CREATE TABLE user_sentinel (value TEXT NOT NULL)');
    await db.insert('user_sentinel', {'value': 'preserve-me'});
    await db.close();

    db = await AppDatabase.open(
      factory: factory,
      path: path,
      migrations: appMigrations,
    );

    for (final source in sources.take(3)) {
      final rows = await db.query(
        'content_licence',
        where: 'id = ?',
        whereArgs: ['lic_$source'],
      );
      expect(rows.single['verification_status'], 'licence_pending');
      expect(rows.single['redistribution_allowed'], isNull);
      expect(rows.single['offline_storage_allowed'], isNull);
      expect(rows.single['verified_on'], isNull);
    }

    final tanzil = await db.query(
      'content_licence',
      where: 'id = ?',
      whereArgs: ['lic_tanzil'],
    );
    expect(tanzil.single['verification_status'], 'verified');
    expect(tanzil.single['redistribution_allowed'], 1);
    expect(tanzil.single['offline_storage_allowed'], 1);

    final sentinel = await db.query('user_sentinel');
    expect(sentinel.single['value'], 'preserve-me');
    expect(await db.getVersion(), latestVersion(appMigrations));
    await db.close();
  });
}
