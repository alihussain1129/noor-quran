import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/prayer/data/location_service.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';
import 'package:noor/features/prayer/presentation/prayer_screen.dart';
import 'package:noor/features/prayer/presentation/prayer_settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2026, 11, 21, 12);

class _FakeLocation implements LocationService {
  const _FakeLocation(this.result);
  final LocationResult result;

  @override
  Future<LocationResult> fetch() async => result;
}

Future<Widget> _host(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  LocationResult? result,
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
      if (result != null)
        locationServiceProvider.overrideWithValue(_FakeLocation(result)),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: PrayerScreen(now: _now),
    ),
  );
}

const _saved = {'prayer.lat': 31.5204, 'prayer.lon': 74.3587};

void main() {
  testWidgets('without a location it asks and shows no times', (tester) async {
    await tester.pumpWidget(await _host(tester));
    await tester.pumpAndSettle();
    expect(find.text('Use my location'), findsOneWidget);
    expect(find.text('Fajr'), findsNothing);
  });

  testWidgets('a refused permission shows a plain message and no times', (
    tester,
  ) async {
    await tester.pumpWidget(
      await _host(tester, result: const LocationResult(LocationOutcome.denied)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Location permission was refused'),
      findsOneWidget,
    );
    expect(find.text('Fajr'), findsNothing);
  });

  testWidgets('a found location shows the times and is saved', (tester) async {
    await tester.pumpWidget(
      await _host(
        tester,
        result: const LocationResult(
          LocationOutcome.ok,
          latitude: 31.5204,
          longitude: 74.3587,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();
    for (final label in [
      'Fajr',
      'Sunrise',
      'Dhuhr',
      'Asr',
      'Maghrib',
      'Isha',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    final p = await SharedPreferences.getInstance();
    expect(p.getDouble('prayer.lat'), 31.5204);
  });

  testWidgets('manual city selection saves approximate coordinates', (tester) async {
    await tester.pumpWidget(await _host(tester));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enter location manually'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lahore'));
    await tester.tap(find.text('Save location'));
    await tester.pumpAndSettle();
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getDouble('prayer.lat'), 31.5204);
    expect(preferences.getDouble('prayer.lon'), 74.3587);
    expect(find.text('Fajr'), findsWidgets);
  });

  testWidgets('a saved location shows the times at once', (tester) async {
    await tester.pumpWidget(await _host(tester, prefs: _saved));
    await tester.pumpAndSettle();
    expect(find.text('Fajr'), findsWidgets);
    expect(find.text('Use my location'), findsNothing);
    expect(find.textContaining('differ by a few minutes'), findsOneWidget);
  });

  testWidgets('prayer settings are separate from the daily timetable', (tester) async {
    await tester.pumpWidget(await _host(tester, prefs: _saved));
    await tester.pumpAndSettle();
    expect(find.text('Calculation method'), findsNothing);
    await tester.tap(find.byTooltip('Prayer settings'));
    await tester.pumpAndSettle();
    expect(find.byType(PrayerSettingsScreen), findsOneWidget);
    expect(find.text('Calculation method'), findsOneWidget);
    expect(find.text('Notifications & alarms'), findsOneWidget);
  });

  testWidgets('the chosen method and Asr rule are saved in settings', (tester) async {
    await tester.pumpWidget(await _host(tester, prefs: _saved));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Prayer settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<PrayerMethod>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Egyptian General Authority of Survey').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text("Standard (Shafi'i, Maliki, Hanbali)"));
    await tester.pumpAndSettle();
    final p = await SharedPreferences.getInstance();
    expect(p.getString('prayer.method'), 'egyptian');
    expect(p.getBool('prayer.hanafi'), false);
  });
}
