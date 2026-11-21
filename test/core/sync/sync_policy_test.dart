import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/sync/sync_policy.dart';

void main() {
  final now = DateTime.utc(2026, 11, 21, 12);

  SyncStatus at(Duration age) =>
      evaluateSync(lastSuccess: now.subtract(age), now: now);

  test('never synced has no local copy', () {
    final s = evaluateSync(lastSuccess: null, now: now);
    expect(s.freshness, SyncFreshness.neverSynced);
    expect(s.hasLocalCopy, isFalse);
  });

  test('age boundaries: 6 days is due, 7 days is overdue', () {
    expect(
      at(const Duration(days: 5, hours: 23)).freshness,
      SyncFreshness.fresh,
    );
    expect(at(const Duration(days: 6)).freshness, SyncFreshness.due);
    expect(at(const Duration(days: 6, hours: 23)).freshness, SyncFreshness.due);
    expect(at(const Duration(days: 7)).freshness, SyncFreshness.overdue);
  });

  test('an overdue copy is still readable offline', () {
    final s = at(const Duration(days: 30));
    expect(s.freshness, SyncFreshness.overdue);
    expect(s.hasLocalCopy, isTrue);
  });

  test('a clock set backwards asks for a sync', () {
    final s = evaluateSync(
      lastSuccess: now.add(const Duration(days: 1)),
      now: now,
    );
    expect(s.freshness, SyncFreshness.due);
  });

  test('sync is attempted only when online and not fresh', () {
    final fresh = at(const Duration(days: 1));
    final due = at(const Duration(days: 6));
    expect(shouldAttemptSync(fresh, online: true), isFalse);
    expect(shouldAttemptSync(due, online: true), isTrue);
    expect(shouldAttemptSync(due, online: false), isFalse);
    expect(
      shouldAttemptSync(
        evaluateSync(lastSuccess: null, now: now),
        online: true,
      ),
      isTrue,
    );
  });
}
