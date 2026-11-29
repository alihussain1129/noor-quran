import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/more/data/onboarding_profile.dart';
import 'package:noor/features/more/presentation/begin_screen.dart';
import 'package:noor/features/more/presentation/my_info_screen.dart';
import 'package:noor/features/more/presentation/welcome_screen.dart';
import 'package:noor/features/more/presentation/creator_screen.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';
import 'package:noor/features/quran/data/translation_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container([Map<String, Object> v = const {}]) async {
  SharedPreferences.setMockInitialValues(v);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test(
    'empty My Info keeps existing prayer settings and writes no flag',
    () async {
      final c = await _container({
        'prayer.method': 'egyptian',
        'prayer.lat': 10.0,
        'prayer.lon': 20.0,
      });
      await c
          .read(onboardingDraftProvider.notifier)
          .commit(markWelcomeDone: false);
      final s = c.read(prayerSettingsProvider);
      expect(s.method, PrayerMethod.egyptian);
      expect(s.latitude, 10.0);
      expect(s.longitude, 20.0);
      expect(c.read(sharedPrefsProvider).getBool(kWelcomeCompletedKey), isNull);
    },
  );

  test('chosen method, city and translation are saved locally', () async {
    final c = await _container();
    final n = c.read(onboardingDraftProvider.notifier);
    n.setName('  Ali ');
    n.setMethod(PrayerMethod.northAmerica);
    n.setCity(0);
    n.setTranslationLang('both');
    await n.commit(markWelcomeDone: true);
    final p = c.read(sharedPrefsProvider);
    expect(p.getString(kProfileNameKey), 'Ali');
    expect(p.getString(kProfileCityKey), isNotNull);
    expect(p.getString(kProfileTranslationKey), 'both');
    expect(p.getBool(kWelcomeCompletedKey), true);
    expect(c.read(prayerSettingsProvider).method, PrayerMethod.northAmerica);
    expect(c.read(prayerSettingsProvider).hasLocation, true);
    expect(c.read(showEnglishProvider), true);
  });

  test('a prefilled city is not re-applied unless touched', () async {
    final c = await _container({
      'profile.city': 'Karachi',
      'prayer.lat': 1.5,
      'prayer.lon': 2.5,
    });
    await c
        .read(onboardingDraftProvider.notifier)
        .commit(markWelcomeDone: false);
    expect(c.read(prayerSettingsProvider).latitude, 1.5);
  });

  testWidgets('Welcome → Creator → My Info → Begin → Home, with Back keeping values', (
    t,
  ) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    final c = await _container();
    final router = GoRouter(
      initialLocation: '/welcome',
      routes: [
        GoRoute(
          path: '/welcome',
          builder: (_, _) => const WelcomeScreen(),
          routes: [
            GoRoute(path: 'creator', builder: (_, _) => const CreatorScreen()),
            GoRoute(path: 'info', builder: (_, _) => const MyInfoScreen()),
            GoRoute(path: 'begin', builder: (_, _) => const BeginScreen()),
          ],
        ),
        GoRoute(
          path: '/home',
          builder: (_, _) => const Text('HOME-PLACEHOLDER'),
        ),
      ],
    );
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Welcome to Noor'), findsOneWidget);
    expect(c.read(sharedPrefsProvider).getBool(kWelcomeCompletedKey), isNull);

    await t.tap(find.byKey(const Key('onb-next')));
    await t.pumpAndSettle();
    expect(find.text('About the Creator'), findsOneWidget);
    await t.tap(find.byKey(const Key('creator-next')));
    await t.pumpAndSettle();
    expect(find.text('My Info'), findsOneWidget);
    await t.enterText(find.byKey(const Key('onb-name')), 'Ali');
    await t.tap(find.byKey(const Key('onb-next')));
    await t.pumpAndSettle();
    expect(find.text('Begin Using Noor'), findsOneWidget);
    expect(find.text('Ali'), findsOneWidget);

    await t.tap(find.byKey(const Key('onb-back')));
    await t.pumpAndSettle();
    expect(find.text('My Info'), findsOneWidget);
    expect(find.text('Ali'), findsOneWidget);
    await t.tap(find.byKey(const Key('onb-next')));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('onb-begin')));
    await t.pumpAndSettle();
    expect(find.text('HOME-PLACEHOLDER'), findsOneWidget);
    final p = c.read(sharedPrefsProvider);
    expect(p.getBool(kWelcomeCompletedKey), true);
    expect(p.getString(kProfileNameKey), 'Ali');
  });
}
