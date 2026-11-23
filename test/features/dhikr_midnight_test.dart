import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/more/data/dhikr_store.dart';
import 'package:noor/features/more/presentation/dhikr_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Counter names are test placeholders. No dhikr text is used.
final _d23 = DateTime(2026, 11, 23);
final _d24 = DateTime(2026, 11, 24);

Future<SharedPreferences> _seed(WidgetTester t, int taps) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await t.runAsync(() async {
    final s = DhikrStore(prefs, clock: () => DateTime(2026, 11, 23, 12));
    await s.create('Counter 1');
    for (var i = 0; i < taps; i++) {
      await s.increment(s.counters.first.id);
    }
  });
  return prefs;
}

Future<void> _host(
  WidgetTester t,
  SharedPreferences prefs,
  DateTime Function() clock,
) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        dhikrClockProvider.overrideWithValue(clock),
      ],
      child: const MaterialApp(home: DhikrScreen()),
    ),
  );
  await t.pumpAndSettle();
}

// Label-independent: "<today>: N · <total>: M".
Finder _counts(int today, int total) =>
    find.textContaining(RegExp(': $today · .*: $total'));

void main() {
  testWidgets('before midnight the screen shows the day\'s count', (t) async {
    final prefs = await _seed(t, 2);
    await _host(t, prefs, () => DateTime(2026, 11, 23, 20));
    expect(_counts(2, 2), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('crossing midnight with the screen open starts a new day', (
    t,
  ) async {
    final prefs = await _seed(t, 2);
    var now = DateTime(2026, 11, 23, 23, 59, 50);
    await _host(t, prefs, () => now);
    expect(_counts(2, 2), findsOneWidget);
    now = DateTime(2026, 11, 24, 0, 0, 5);
    await t.pump(const Duration(seconds: 11));
    expect(_counts(0, 2), findsOneWidget); // today reset, lifetime kept
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('resuming after midnight refreshes the day', (t) async {
    final prefs = await _seed(t, 2);
    var now = DateTime(2026, 11, 23, 23);
    await _host(t, prefs, () => now);
    now = DateTime(2026, 11, 24, 8);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(_counts(0, 2), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('first count of the new day keeps the previous day', (t) async {
    final prefs = await _seed(t, 2);
    var now = DateTime(2026, 11, 23, 23, 59, 50);
    await _host(t, prefs, () => now);
    now = DateTime(2026, 11, 24, 0, 0, 5);
    await t.pump(const Duration(seconds: 11));
    final c = ProviderScope.containerOf(t.element(find.byType(DhikrScreen)));
    final store = c.read(dhikrStoreProvider);
    await t.runAsync(() => store.increment(store.counters.first.id));
    final k = store.counters.first;
    expect(k.count, 3);
    expect(k.todayCount(DhikrStore.dayKey(_d24)), 1);
    expect(k.todayCount(DhikrStore.dayKey(_d23)), 2);
    await t.pumpWidget(const SizedBox());
  });
}
