import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/home/data/daily_ayah.dart';
import 'package:noor/features/home/presentation/home_screen.dart';
import 'package:noor/features/quran/data/quran_models.dart';
import 'package:noor/features/quran/data/quran_providers.dart';
import 'package:noor/features/quran/data/surah_meta_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Fixture text is fake on purpose.
final _day = DateTime(2026, 11, 21);

Future<Widget> _host(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  bool quranInstalled = true,
  GoRouter? router,
}) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(p),
      surahAyahsProvider.overrideWith((ref, s) async {
        if (!quranInstalled) throw StateError('not installed');
        return [
          for (var i = 1; i <= 300; i++)
            Ayah(surah: s, number: i, text: 'TEST-AYAH-$s-$i'),
        ];
      }),
    ],
    child: router == null
        ? MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: HomeScreen(today: _day),
          )
        : MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
  );
}

void main() {
  testWidgets('shows the header, next-prayer panel and eight shortcuts', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(tester));
    await tester.pumpAndSettle();
    expect(find.text('Noor'), findsOneWidget);
    expect(find.text('Next prayer'), findsOneWidget);
    for (final label in [
      'Quran',
      'Prayer',
      'Qibla',
      'Dhikr',
      'Duas & Adhkar',
      'Hadith',
      'Islamic calendar',
      'Wallpaper',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.byTooltip('More'), findsOneWidget);
  });

  testWidgets('shows a clock in the header', (tester) async {
    await tester.pumpWidget(await _host(tester));
    await tester.pumpAndSettle();
    expect(find.textContaining('12:00:00'), findsOneWidget);
  });

  testWidgets('without a location Home asks to set it up', (tester) async {
    await tester.pumpWidget(await _host(tester));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tap to allow'), findsOneWidget);
    expect(find.byKey(const ValueKey('next-prayer-countdown')), findsNothing);
  });

  testWidgets('with a saved location Home shows the next prayer countdown', (
    tester,
  ) async {
    await tester.pumpWidget(
      await _host(
        tester,
        prefs: {'prayer.lat': 31.5204, 'prayer.lon': 74.3587},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('next-prayer-countdown')), findsOneWidget);
    expect(find.textContaining('Tap to allow'), findsNothing);
  });

  testWidgets('the Duas shortcut opens the Duas route', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => HomeScreen(today: _day),
        ),
        GoRoute(
          path: '/more/duas',
          builder: (_, _) => const Scaffold(body: Text('DUAS ROUTE')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(await _host(tester, router: router));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duas & Adhkar'));
    await tester.pumpAndSettle();
    expect(find.text('DUAS ROUTE'), findsOneWidget);
  });

  testWidgets('continue reading follows the saved position', (tester) async {
    await tester.pumpWidget(
      await _host(tester, prefs: {'lastread.surah': 2, 'lastread.ayah': 5}),
    );
    await tester.pumpAndSettle();
    expect(find.text('Continue reading'), findsOneWidget);
    expect(
      find.text('${surahMetaData[1].transliteration} · Ayah 5'),
      findsOneWidget,
    );
  });

  testWidgets('no continue-reading panel without a saved position', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(tester));
    await tester.pumpAndSettle();
    expect(find.text('Continue reading'), findsNothing);
  });

  testWidgets('daily ayah comes from the installed Quran', (tester) async {
    final r = dailyAyahFor(_day);
    await tester.pumpWidget(await _host(tester));
    await tester.pumpAndSettle();
    expect(find.text('Daily verse'), findsOneWidget);
    expect(find.text('TEST-AYAH-${r.surah}-${r.ayah}'), findsOneWidget);
  });

  testWidgets('without the Quran installed it shows the honest note', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(tester, quranInstalled: false));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Quran text is added only after its source and licence are verified.',
      ),
      findsOneWidget,
    );
  });
}
