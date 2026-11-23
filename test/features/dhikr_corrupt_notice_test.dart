import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/more/data/dhikr_store.dart';
import 'package:noor/features/more/presentation/dhikr_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _host(
  WidgetTester t,
  Map<String, Object> initial, {
  String lang = 'en',
}) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  t.view.physicalSize = const Size(800, 3200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        locale: Locale(lang),
        supportedLocales: const [Locale('en'), Locale('ur'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const DhikrScreen(),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('unreadable saved data shows a notice and keeps the data', (
    t,
  ) async {
    await _host(t, {dhikrPrefsKey: 'not json'});
    expect(find.byKey(const Key('dhikr-corrupt-note')), findsOneWidget);
    expect(find.textContaining('could not be read'), findsOneWidget);
  });

  testWidgets('the notice is shown in Urdu and Arabic too', (t) async {
    for (final lang in ['ur', 'ar']) {
      await _host(t, {dhikrPrefsKey: '{"v":2,"counters":[]}'}, lang: lang);
      expect(find.byKey(const Key('dhikr-corrupt-note')), findsOneWidget);
    }
  });

  testWidgets('with no saved data there is no notice', (t) async {
    await _host(t, {});
    expect(find.byKey(const Key('dhikr-corrupt-note')), findsNothing);
  });
}
