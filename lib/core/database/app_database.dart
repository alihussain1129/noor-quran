import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'app_migrations.dart';
import 'migration.dart';

abstract final class AppDatabase {
  static const fileName = 'noor.db';

  /// Opens (and creates/upgrades) the local database.
  /// [factory], [path] and [migrations] exist so tests can inject their own.
  static Future<Database> open({
    DatabaseFactory? factory,
    String? path,
    List<Migration>? migrations,
    bool singleInstance = true,
  }) async {
    final f = factory ?? databaseFactory;
    final steps = migrations ?? appMigrations;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), fileName);

    return f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        singleInstance: singleInstance,
        version: latestVersion(steps),
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) =>
            applyMigrations(db, steps, from: 0, to: version),
        onUpgrade: (db, oldV, newV) =>
            applyMigrations(db, steps, from: oldV, to: newV),
      ),
    );
  }
}
