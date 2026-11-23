import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/more/data/islamic_calendar.dart';
import 'package:noor/features/more/presentation/calendar_screen.dart';
import 'package:noor/features/wallpaper_studio/data/hijri.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final today = DateTime(2026, 11, 23);

  test('the Islamic epoch day number is as documented', () {
    // 19 July 622 (proleptic Gregorian) = 16 July 622 Julian = 1 Muharram 1 AH.
    expect(julianDayNumber(622, 7, 19), 1948440);
  });

  test('the month is consecutive, starts at 1 and has 29 or 30 days', () {
    for (var i = 0; i < 400; i += 7) {
      final d = DateTime(2026, 1, 1 + i);
      final m = hijriMonthOf(d);
      expect(m.length, anyOf(29, 30), reason: 'day $i');
      for (var k = 0; k < m.length; k++) {
        expect(m[k].hijri.day, k + 1);
        expect(m[k].hijri.month, m.first.hijri.month);
        if (k > 0) {
          expect(
            m[k].date,
            DateTime(m[0].date.year, m[0].date.month, m[0].date.day + k),
          );
        }
      }
    }
  });

  test('+1 offset gives the next day and -1 the previous day', () {
    final d = DateTime(2026, 11, 23);
    expect(
      hijriFromGregorian(d, offsetDays: 1),
      hijriFromGregorian(DateTime(2026, 11, 24)),
    );
    expect(
      hijriFromGregorian(d, offsetDays: -1),
      hijriFromGregorian(DateTime(2026, 11, 22)),
    );
  });

  test('every listed event appears within a year, sorted, on its own date', () {
    final u = upcomingEvents(today);
    expect(u.map((e) => e.event.name).toSet(), {
      for (final e in islamicEvents) e.name,
    });
    for (var i = 0; i < u.length; i++) {
      expect(u[i].hijri.month, u[i].event.month);
      expect(u[i].hijri.day, u[i].event.day);
      expect(u[i].daysAway, greaterThanOrEqualTo(0));
      expect(u[i].daysAway, lessThanOrEqualTo(400));
      if (i > 0) expect(u[i].date.isBefore(u[i - 1].date), isFalse);
    }
  });

  test('an event falling today is reported as 0 days away', () {
    final first = upcomingEvents(today).first;
    final again = upcomingEvents(first.date);
    expect(again.first.event.name, first.event.name);
    expect(again.first.daysAway, 0);
  });

  test('the adjustment is clamped and saved', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(c.dispose);
    expect(c.read(hijriOffsetProvider), 0);
    await c.read(hijriOffsetProvider.notifier).set(1);
    expect(c.read(wallpaperSettingsProvider).hijriOffset, 1);
    await c.read(hijriOffsetProvider.notifier).set(5);
    expect(c.read(hijriOffsetProvider), 1);
    final c2 = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(c2.dispose);
    expect(c2.read(hijriOffsetProvider), 1);
  });

  testWidgets('the screen explains moon sighting and saves the adjustment', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CalendarScreen(today: today),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('moon sighting'), findsWidgets);
    expect(find.text('Upcoming dates'), findsOneWidget);
    await tester.tap(find.text('+1 day'));
    await tester.pumpAndSettle();
    expect(WallpaperSettingsStore(prefs).load().hijriOffset, 1);
  });
}
