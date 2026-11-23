import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/prefs.dart';

const dhikrPrefsKey = 'dhikr.v1';
const dhikrMaxCounters = 100;
const dhikrMaxNameLength = 60;
const dhikrMaxTarget = 100000;
const dhikrMaxCount = 100000000;
const _maxHistoryDays = 400;

final _dayRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');

class InvalidDhikr implements Exception {
  const InvalidDhikr(this.message);
  final String message;
  @override
  String toString() => 'Invalid dhikr: $message';
}

/// A counter the user created. The name is typed by the user; the app never
/// supplies any religious text.
class DhikrCounter {
  const DhikrCounter({
    required this.id,
    required this.name,
    required this.target,
    required this.count,
    required this.daily,
    required this.createdOn,
  });

  final String id;
  final String name;

  /// 0 means no target.
  final int target;
  final int count;

  /// Net taps per day, keyed yyyy-MM-dd. Kept when the counter is reset.
  final Map<String, int> daily;
  final String createdOn;

  bool get hasTarget => target > 0;
  bool get targetReached => hasTarget && count >= target;
  double get progress => hasTarget ? (count / target).clamp(0.0, 1.0) : 0.0;
  int todayCount(String dayKey) => daily[dayKey] ?? 0;

  DhikrCounter copyWith({
    String? name,
    int? target,
    int? count,
    Map<String, int>? daily,
  }) => DhikrCounter(
    id: id,
    name: name ?? this.name,
    target: target ?? this.target,
    count: count ?? this.count,
    daily: daily ?? this.daily,
    createdOn: createdOn,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'target': target,
    'count': count,
    'daily': daily,
    'createdOn': createdOn,
  };

  /// Strict: returns null for anything that is not exactly valid.
  static DhikrCounter? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    final name = j['name'];
    final target = j['target'];
    final count = j['count'];
    final daily = j['daily'];
    final created = j['createdOn'];
    if (id is! String ||
        id.isEmpty ||
        name is! String ||
        name.trim().isEmpty ||
        name.length > dhikrMaxNameLength ||
        target is! int ||
        target < 0 ||
        target > dhikrMaxTarget ||
        count is! int ||
        count < 0 ||
        count > dhikrMaxCount ||
        daily is! Map ||
        created is! String) {
      return null;
    }
    final d = <String, int>{};
    for (final e in daily.entries) {
      final k = e.key;
      final v = e.value;
      if (k is! String || !_dayRe.hasMatch(k) || v is! int || v < 0) {
        return null;
      }
      d[k] = v;
    }
    return DhikrCounter(
      id: id,
      name: name,
      target: target,
      count: count,
      daily: d,
      createdOn: created,
    );
  }
}

class DhikrStore {
  DhikrStore(this._prefs, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _counters = _load();
  }

  final SharedPreferences _prefs;
  final DateTime Function() _clock;
  late List<DhikrCounter> _counters;

  /// True when stored data could not be read. The unreadable text is kept
  /// under `dhikr.v1.corrupt` and is never overwritten.
  bool corruptDataKept = false;

  List<DhikrCounter> get counters => List.unmodifiable(_counters);
  String get todayKey => dayKey(_clock());

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  DhikrCounter? byId(String id) {
    for (final c in _counters) {
      if (c.id == id) return c;
    }
    return null;
  }

  int todayTotal() => _counters.fold(0, (n, c) => n + c.todayCount(todayKey));

  /// Newest first, [n] days including today.
  List<({String day, int count})> lastDays(DhikrCounter c, int n) {
    final now = _clock();
    final out = <({String day, int count})>[];
    for (var i = 0; i < n; i++) {
      final k = dayKey(DateTime(now.year, now.month, now.day - i));
      out.add((day: k, count: c.daily[k] ?? 0));
    }
    return out;
  }

  List<DhikrCounter> _load() {
    final raw = _prefs.getString(dhikrPrefsKey);
    if (raw == null) return [];
    try {
      final j = jsonDecode(raw);
      if (j is Map && j['v'] == 1 && j['counters'] is List) {
        final out = <DhikrCounter>[];
        for (final e in j['counters'] as List) {
          final c = DhikrCounter.fromJson(e);
          if (c == null) throw const FormatException('bad counter');
          out.add(c);
        }
        return out;
      }
    } on FormatException {
      // fall through to the corrupt-data path
    }
    corruptDataKept = true;
    if (_prefs.getString('$dhikrPrefsKey.corrupt') == null) {
      unawaited(_prefs.setString('$dhikrPrefsKey.corrupt', raw));
    }
    return [];
  }

  Future<void> _save(List<DhikrCounter> previous) async {
    final ok = await _prefs.setString(
      dhikrPrefsKey,
      jsonEncode({
        'v': 1,
        'counters': [for (final c in _counters) c.toJson()],
      }),
    );
    if (!ok) {
      _counters = previous;
      throw const InvalidDhikr('could not save');
    }
  }

  /// Memory is updated before the first await, so rapid taps never lose a
  /// count; the write follows.
  Future<void> _mutate(String id, DhikrCounter Function(DhikrCounter) f) {
    final i = _counters.indexWhere((c) => c.id == id);
    if (i < 0) return Future.error(const InvalidDhikr('unknown counter'));
    final prev = _counters;
    final next = [...prev];
    next[i] = f(prev[i]);
    _counters = next;
    return _save(prev);
  }

  static String _validName(String name) {
    final n = name.trim();
    if (n.isEmpty) throw const InvalidDhikr('name is empty');
    if (n.length > dhikrMaxNameLength) {
      throw const InvalidDhikr('name is too long');
    }
    return n;
  }

  static void _validTarget(int t) {
    if (t < 0 || t > dhikrMaxTarget) {
      throw const InvalidDhikr('target out of range');
    }
  }

  static Map<String, int> _prune(Map<String, int> daily) {
    if (daily.length <= _maxHistoryDays) return daily;
    final keys = daily.keys.toList()..sort();
    final keep = keys.sublist(keys.length - _maxHistoryDays).toSet();
    return {
      for (final e in daily.entries)
        if (keep.contains(e.key)) e.key: e.value,
    };
  }

  Future<DhikrCounter> create(String name, {int target = 0}) async {
    final n = _validName(name);
    _validTarget(target);
    if (_counters.length >= dhikrMaxCounters) {
      throw const InvalidDhikr('too many counters');
    }
    final base = 'd${_clock().microsecondsSinceEpoch}';
    var id = base;
    var i = 0;
    while (byId(id) != null) {
      id = '${base}_${++i}';
    }
    final c = DhikrCounter(
      id: id,
      name: n,
      target: target,
      count: 0,
      daily: const <String, int>{},
      createdOn: todayKey,
    );
    final prev = _counters;
    _counters = [...prev, c];
    await _save(prev);
    return c;
  }

  Future<void> update(String id, {required String name, required int target}) {
    final String n;
    try {
      n = _validName(name);
      _validTarget(target);
    } on InvalidDhikr catch (e) {
      return Future.error(e);
    }
    return _mutate(id, (c) => c.copyWith(name: n, target: target));
  }

  Future<void> increment(String id) => _mutate(id, (c) {
    if (c.count >= dhikrMaxCount) return c;
    final k = todayKey;
    return c.copyWith(
      count: c.count + 1,
      daily: _prune({...c.daily, k: (c.daily[k] ?? 0) + 1}),
    );
  });

  Future<void> decrement(String id) => _mutate(id, (c) {
    if (c.count <= 0) return c;
    final k = todayKey;
    final t = c.daily[k] ?? 0;
    return c.copyWith(
      count: c.count - 1,
      daily: t > 0 ? {...c.daily, k: t - 1} : c.daily,
    );
  });

  /// Sets the count to zero. Daily history is kept.
  Future<void> reset(String id) => _mutate(id, (c) => c.copyWith(count: 0));

  Future<void> delete(String id) {
    if (byId(id) == null) {
      return Future.error(const InvalidDhikr('unknown counter'));
    }
    final prev = _counters;
    _counters = [
      for (final c in prev)
        if (c.id != id) c,
    ];
    return _save(prev);
  }
}

/// The time source for Dhikr. Tests override it to cross midnight.
final dhikrClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final dhikrStoreProvider = Provider<DhikrStore>(
  (ref) => DhikrStore(
    ref.watch(sharedPrefsProvider),
    clock: ref.watch(dhikrClockProvider),
  ),
);
