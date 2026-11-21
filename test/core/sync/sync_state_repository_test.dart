import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/core/sync/sync_state_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  const filter = 'quran_core:1;mushafs:6';
  final t1 = DateTime.utc(2026, 11, 21, 10);
  final t2 = DateTime.utc(2026, 11, 22, 10);

  Future<SyncStateRepository> open() async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    return SyncStateRepository(db);
  }

  test('no state before the first sync', () async {
    final repo = await open();
    expect(await repo.get(SyncEnvironment.production), isNull);
    expect(await repo.usableToken(SyncEnvironment.production, filter), isNull);
  });

  test('success stores the token and time', () async {
    final repo = await open();
    await repo.recordSuccess(SyncEnvironment.production, filter, 'tok1', t1);
    final s = (await repo.get(SyncEnvironment.production))!;
    expect(s.syncToken, 'tok1');
    expect(s.lastSuccessAt, t1);
    expect(s.lastError, isNull);
    expect(await repo.usableToken(SyncEnvironment.production, filter), 'tok1');
  });

  test('failure keeps the last valid token and success time', () async {
    final repo = await open();
    await repo.recordSuccess(SyncEnvironment.production, filter, 'tok1', t1);
    await repo.recordFailure(SyncEnvironment.production, filter, 'offline', t2);
    final s = (await repo.get(SyncEnvironment.production))!;
    expect(s.syncToken, 'tok1');
    expect(s.lastSuccessAt, t1);
    expect(s.lastAttemptAt, t2);
    expect(s.lastError, 'offline');
  });

  test('a changed resource filter never reuses the old token', () async {
    final repo = await open();
    await repo.recordSuccess(SyncEnvironment.production, filter, 'tok1', t1);
    expect(
      await repo.usableToken(
        SyncEnvironment.production,
        'quran_core:1;mushafs:7',
      ),
      isNull,
    );
  });

  test('prelive and production state never mix', () async {
    final repo = await open();
    await repo.recordSuccess(SyncEnvironment.prelive, filter, 'pre', t1);
    expect(await repo.get(SyncEnvironment.production), isNull);
    expect(await repo.usableToken(SyncEnvironment.production, filter), isNull);
  });
}
