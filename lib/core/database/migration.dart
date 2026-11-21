import 'package:sqflite/sqflite.dart';

typedef MigrationStep = Future<void> Function(Database db);

/// One numbered schema change. Never edit a released migration; add a new one.
class Migration {
  const Migration(this.version, this.up);
  final int version;
  final MigrationStep up;
}

int latestVersion(List<Migration> all) =>
    all.map((m) => m.version).fold(0, (a, b) => a > b ? a : b);

/// Runs every migration with from < version <= to, in order.
Future<void> applyMigrations(
  Database db,
  List<Migration> all, {
  required int from,
  required int to,
}) async {
  final steps = all.where((m) => m.version > from && m.version <= to).toList()
    ..sort((a, b) => a.version.compareTo(b.version));
  for (final m in steps) {
    await m.up(db);
  }
}
