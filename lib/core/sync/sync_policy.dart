/// Quran Foundation requires a Content Sync at least every 7 days when
/// connectivity permits. We treat a copy as due a day early for margin.
const syncDueAfter = Duration(days: 6);
const syncMaxAge = Duration(days: 7);

enum SyncFreshness { neverSynced, fresh, due, overdue }

class SyncStatus {
  const SyncStatus(this.freshness, this.age);
  final SyncFreshness freshness;
  final Duration? age;

  /// An overdue copy may still be read offline. Only "never synced" has no
  /// local copy to fall back on.
  bool get hasLocalCopy => freshness != SyncFreshness.neverSynced;
}

SyncStatus evaluateSync({
  required DateTime? lastSuccess,
  required DateTime now,
}) {
  if (lastSuccess == null) {
    return const SyncStatus(SyncFreshness.neverSynced, null);
  }
  final age = now.difference(lastSuccess);
  // Clock moved backwards: age cannot be trusted, so ask for a sync.
  if (age.isNegative) {
    return SyncStatus(SyncFreshness.due, age);
  }
  if (age >= syncMaxAge) {
    return SyncStatus(SyncFreshness.overdue, age);
  }
  if (age >= syncDueAfter) {
    return SyncStatus(SyncFreshness.due, age);
  }
  return SyncStatus(SyncFreshness.fresh, age);
}

/// Attempt a sync only when online and the copy is not fresh.
bool shouldAttemptSync(SyncStatus status, {required bool online}) {
  return online && status.freshness != SyncFreshness.fresh;
}
