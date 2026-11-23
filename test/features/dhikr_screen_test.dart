import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/more/data/dhikr_store.dart';
import 'package:noor/features/more/presentation/dhikr_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Counter names are placeholders typed by the test. No dhikr text is used.
Future<SharedPreferences> _prefs(WidgetTester t, {int counters = 0}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  if (counters > 0) {
    await t.runAsync(() async {
      final s = DhikrStore(prefs);
      for (var i = 0; i < counters; i++) {
        await s.create('Counter ${i + 1}', target: i == 0 ? 3 : 0);
      }
    });
  }
  return prefs;
}

Future<void> _host(
  WidgetTester t,
  SharedPreferences prefs, {
  String lang = 'en',
  double textScale = 1,
}) async {
  t.view.physicalSize = const Size(800, 3200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        locale: Locale(lang),
        supportedLocales: const [Locale('en'), Locale('ur'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const DhikrScreen(),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('with no counters it says so and invents none', (t) async {
    await _host(t, await _prefs(t));
    expect(find.text(dhikrStrings['en']!['empty']!), findsOneWidget);
    expect(find.byType(Card), findsNothing);
  });

  testWidgets('a counter can be created with a typed name and target', (
    t,
  ) async {
    final prefs = await _prefs(t);
    await _host(t, prefs);
    await t.tap(find.byKey(const Key('dhikr-add')));
    await t.pumpAndSettle();
    await t.tap(find.byType(TextField).first);
    await t.enterText(find.byType(TextField).first, 'My counter');
    await t.enterText(find.byType(TextField).last, '10');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('My counter'), findsOneWidget);
    expect(DhikrStore(prefs).counters.single.target, 10);
  });

  testWidgets('an empty name or bad target is refused with a message', (
    t,
  ) async {
    final prefs = await _prefs(t);
    await _host(t, prefs);
    await t.tap(find.byKey(const Key('dhikr-add')));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'abc');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('A name is required.'), findsOneWidget);
    expect(find.textContaining('whole number'), findsOneWidget);
    expect(DhikrStore(prefs).counters, isEmpty);
  });

  testWidgets('tapping counts, minus decreases, state is saved', (t) async {
    final prefs = await _prefs(t, counters: 1);
    await _host(t, prefs);
    await t.tap(find.text('Counter 1'));
    await t.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byKey(const Key('dhikr-tap')));
      await t.pump();
    }
    expect(
      find.descendant(
        of: find.byKey(const Key('dhikr-count')),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
    expect(find.text('Target reached'), findsOneWidget);
    await t.tap(find.byTooltip('Decrease by one'));
    await t.pump();
    expect(find.text('2'), findsWidgets);
    await t.pumpAndSettle();
    expect(DhikrStore(prefs).counters.single.count, 2);
  });

  testWidgets('reset asks first and cancel keeps the count', (t) async {
    final prefs = await _prefs(t, counters: 1);
    await _host(t, prefs);
    await t.tap(find.text('Counter 1'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dhikr-tap')));
    await t.pump();
    await t.tap(find.byTooltip('Reset'));
    await t.pumpAndSettle();
    expect(find.text(dhikrStrings['en']!['resetQ']!), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(DhikrStore(prefs).counters.single.count, 1);
    await t.tap(find.byTooltip('Reset'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reset'));
    await t.pumpAndSettle();
    expect(DhikrStore(prefs).counters.single.count, 0);
  });

  testWidgets('delete asks first, then removes the counter', (t) async {
    final prefs = await _prefs(t, counters: 2);
    await _host(t, prefs);
    await t.tap(find.text('Counter 2'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Delete'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect(find.text('Counter 2'), findsNothing);
    expect(find.text('Counter 1'), findsOneWidget);
    expect(DhikrStore(prefs).counters, hasLength(1));
  });

  testWidgets('Urdu and Arabic show their labels and read right to left', (
    t,
  ) async {
    for (final lang in ['ur', 'ar']) {
      await _host(t, await _prefs(t), lang: lang);
      expect(
        find.text(dhikrStrings[lang]!['title']!),
        findsOneWidget,
        reason: lang,
      );
      expect(
        Directionality.of(t.element(find.byType(DhikrScreen))),
        TextDirection.rtl,
        reason: lang,
      );
    }
  });

  testWidgets('the count button has a spoken label', (t) async {
    final handle = t.ensureSemantics();
    addTearDown(handle.dispose);
    await _host(t, await _prefs(t, counters: 1));
    await t.tap(find.text('Counter 1'));
    await t.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp('Tap to count: Counter 1')),
      findsOneWidget,
    );
  });

  testWidgets('large text does not overflow the counter screen', (t) async {
    await _host(t, await _prefs(t, counters: 2), textScale: 2);
    expect(t.takeException(), isNull);
    await t.tap(find.text('Counter 1'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
