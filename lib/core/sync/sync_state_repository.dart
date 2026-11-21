import 'package:sqflite/sqflite.dart';

enum SyncEnvironment { prelive, production }

class SyncStateRecord {
  const SyncStateRecord({
    required this.environment,
    required this.resourceFilter,
    this.syncToken,
    this.lastAttemptAt,
    this.lastSuccessAt,
    this.lastError,
  });

  final SyncEnvironment environment;
  final String resourceFilter;
  final String? syncToken;
  final DateTime? lastAttemptAt;
  final DateTime? lastSuccessAt;
  final String? lastError;
}

String _iso(DateTime t) => t.toUtc().toIso8601String();
DateTime? _parse(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// Checkpoint storage for Content Sync, one row per environment.
/// Holds only the sync checkpoint. Never store secrets or access tokens.
class SyncStateRepository {
  const SyncStateRepository(this.db);
  final Database db;

  Future<SyncStateRecord?> get(SyncEnvironment env) async {
    final rows = await db.query(
      'sync_state',
      where: 'environment = ?',
      whereArgs: [env.name],
    );
    if (rows.isEmpty) {
      return null;
    }
    final r = rows.first;
    return SyncStateRecord(
      environment: env,
      resourceFilter: r['resource_filter']! as String,
      syncToken: r['sync_token'] as String?,
      lastAttemptAt: _parse(r['last_attempt_at']),
      lastSuccessAt: _parse(r['last_success_at']),
      lastError: r['last_error'] as String?,
    );
  }

  /// A stored token is valid only with the same resource filter it was
  /// issued for. A different filter means a fresh bootstrap, so no token.
  Future<String?> usableToken(SyncEnvironment env, String filter) async {
    final s = await get(env);
    if (s == null || s.resourceFilter != filter) {
      return null;
    }
    return s.syncToken;
  }

  Future<void> _ensure(SyncEnvironment env, String filter) async {
    await db.insert('sync_state', {
      'environment': env.name,
      'resource_filter': filter,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> recordAttempt(
    SyncEnvironment env,
    String filter,
    DateTime now,
  ) async {
    await _ensure(env, filter);
    await db.update(
      'sync_state',
      {'last_attempt_at': _iso(now)},
      where: 'environment = ?',
      whereArgs: [env.name],
    );
  }

  /// Call only after every page and snapshot of the run was applied and
  /// validated. This is the only method that changes the token.
  Future<void> recordSuccess(
    SyncEnvironment env,
    String filter,
    String syncToken,
    DateTime now,
  ) async {
    await _ensure(env, filter);
    await db.update(
      'sync_state',
      {
        'resource_filter': filter,
        'sync_token': syncToken,
        'last_attempt_at': _iso(now),
        'last_success_at': _iso(now),
        'last_error': null,
      },
      where: 'environment = ?',
      whereArgs: [env.name],
    );
  }

  /// A failure keeps the old token and last-success time, so the last
  /// valid local copy stays usable and the next run resumes from it.
  Future<void> recordFailure(
    SyncEnvironment env,
    String filter,
    String message,
    DateTime now,
  ) async {
    await _ensure(env, filter);
    await db.update(
      'sync_state',
      {'last_attempt_at': _iso(now), 'last_error': message},
      where: 'environment = ?',
      whereArgs: [env.name],
    );
  }
}
