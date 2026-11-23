import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/more/data/dhikr_store.dart';
import 'package:noor/features/more/presentation/dhikr_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Counter names here are placeholders. No dhikr text is used anywhere.
Future<(SharedPreferences, DhikrStore)> _open({
  DateTime Function()? clock,
  Map<String, Object> initial = const {},
}) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  return (prefs, DhikrStore(prefs, clock: clock));
}

void main() {
  test('a created counter is trimmed, listed and survives a restart', () async {
    final (prefs, s) = await _open();
    final c = await s.create('  Counter A  ', target: 33);
    expect(c.name, 'Counter A');
    expect(s.counters, hasLength(1));
    final again = DhikrStore(prefs);
    expect(again.counters.single.name, 'Counter A');
    expect(again.counters.single.target, 33);
    expect(again.corruptDataKept, isFalse);
  });

  test('invalid names, targets and too many counters are rejected', () async {
    final (_, s) = await _open();
    for (final bad in ['', '   ', 'x' * 61]) {
      await expectLater(s.create(bad), throwsA(isA<InvalidDhikr>()));
    }
    await expectLater(s.create('A', target: -1), throwsA(isA<InvalidDhikr>()));
    await expectLater(
      s.create('A', target: dhikrMaxTarget + 1),
      throwsA(isA<InvalidDhikr>()),
    );
    expect(s.counters, isEmpty);
    for (var i = 0; i < dhikrMaxCounters; i++) {
      await s.create('C$i');
    }
    await expectLater(s.create('one more'), throwsA(isA<InvalidDhikr>()));
  });

  test('increment and decrement persist and never go below zero', () async {
    final (prefs, s) = await _open();
    final c = await s.create('A');
    await s.increment(c.id);
    await s.increment(c.id);
    await s.decrement(c.id);
    expect(s.byId(c.id)!.count, 1);
    await s.decrement(c.id);
    await s.decrement(c.id);
    expect(s.byId(c.id)!.count, 0);
    await s.increment(c.id);
    expect(DhikrStore(prefs).byId(c.id)!.count, 1);
  });

  test('daily progress is kept per day and shown newest first', () async {
    var now = DateTime(2026, 11, 23, 10);
    final (_, s) = await _open(clock: () => now);
    final c = await s.create('A');
    await s.increment(c.id);
    now = DateTime(2026, 11, 24, 9);
    await s.increment(c.id);
    await s.increment(c.id);
    final days = s.lastDays(s.byId(c.id)!, 3);
    expect(days.map((d) => d.day), ['2026-11-24', '2026-11-23', '2026-11-22']);
    expect(days.map((d) => d.count), [2, 1, 0]);
    expect(s.todayTotal(), 2);
  });

  test('decrement only changes today, not earlier days', () async {
    var now = DateTime(2026, 11, 23);
    final (_, s) = await _open(clock: () => now);
    final c = await s.create('A');
    await s.increment(c.id);
    await s.increment(c.id);
    now = DateTime(2026, 11, 24);
    await s.decrement(c.id);
    final got = s.byId(c.id)!;
    expect(got.count, 1);
    expect(got.todayCount('2026-11-24'), 0);
    expect(got.todayCount('2026-11-23'), 2);
  });

  test('reset sets the count to zero and keeps history', () async {
    final (_, s) = await _open(clock: () => DateTime(2026, 11, 23));
    final c = await s.create('A', target: 5);
    await s.increment(c.id);
    await s.reset(c.id);
    final got = s.byId(c.id)!;
    expect(got.count, 0);
    expect(got.todayCount('2026-11-23'), 1);
    expect(got.target, 5);
  });

  test('target progress and reached state', () async {
    final (_, s) = await _open();
    final c = await s.create('A', target: 2);
    expect(s.byId(c.id)!.targetReached, isFalse);
    await s.increment(c.id);
    expect(s.byId(c.id)!.progress, 0.5);
    await s.increment(c.id);
    expect(s.byId(c.id)!.targetReached, isTrue);
    await s.update(c.id, name: 'A', target: 0);
    expect(s.byId(c.id)!.hasTarget, isFalse);
  });

  test('update renames, validates and rejects unknown ids', () async {
    final (_, s) = await _open();
    final c = await s.create('A');
    await s.update(c.id, name: ' B ', target: 10);
    expect(s.byId(c.id)!.name, 'B');
    await expectLater(
      s.update(c.id, name: '', target: 0),
      throwsA(isA<InvalidDhikr>()),
    );
    await expectLater(
      s.update('nope', name: 'X', target: 0),
      throwsA(isA<InvalidDhikr>()),
    );
    await expectLater(s.increment('nope'), throwsA(isA<InvalidDhikr>()));
  });

  test('counters are independent and delete removes one', () async {
    final (prefs, s) = await _open();
    final a = await s.create('A');
    final b = await s.create('B');
    await s.increment(a.id);
    expect(s.byId(b.id)!.count, 0);
    await s.delete(a.id);
    expect(s.byId(a.id), isNull);
    expect(DhikrStore(prefs).counters.single.name, 'B');
    await expectLater(s.delete(a.id), throwsA(isA<InvalidDhikr>()));
  });

  test('unreadable stored data is kept aside and never overwritten', () async {
    for (final bad in [
      'not json',
      '{"v":1,"counters":[{"id":"a"}]}',
      '{"v":2,"counters":[]}',
    ]) {
      final (prefs, s) = await _open(initial: {dhikrPrefsKey: bad});
      expect(s.counters, isEmpty);
      expect(s.corruptDataKept, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(prefs.getString('$dhikrPrefsKey.corrupt'), bad);
      await s.create('fresh');
      expect(prefs.getString('$dhikrPrefsKey.corrupt'), bad);
    }
  });

  test('English, Urdu and Arabic labels have exactly the same keys', () {
    final en = dhikrStrings['en']!.keys.toSet();
    expect(dhikrStrings['ur']!.keys.toSet(), en);
    expect(dhikrStrings['ar']!.keys.toSet(), en);
    for (final lang in dhikrStrings.values) {
      for (final v in lang.values) {
        expect(v.trim(), isNotEmpty);
      }
    }
  });
}
