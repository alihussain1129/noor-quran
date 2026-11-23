import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/more/data/ramadan_times.dart';
import 'package:noor/features/more/presentation/ramadan_screen.dart';
import 'package:noor/features/prayer/data/prayer_calc.dart';
import 'package:noor/features/wallpaper_studio/data/hijri.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime _firstOfRamadan() {
  for (var i = 0; i < 800; i++) {
    final d = DateTime(2027, 1, 1 + i);
    final h = hijriFromGregorian(d);
    if (h.month == 9 && h.day == 1) return d;
  }
  throw StateError('not found');
}

Future<Widget> _host(DateTime now) async {
  SharedPreferences.setMockInitialValues({});
  final p = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [sharedPrefsProvider.overrideWithValue(p)],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: RamadanScreen(now: now),
    ),
  );
}

List<PrayerTime> _day(DateTime d) => [
  PrayerTime(PrayerKind.fajr, DateTime(d.year, d.month, d.day, 5)),
  PrayerTime(PrayerKind.sunrise, DateTime(d.year, d.month, d.day, 6, 30)),
  PrayerTime(PrayerKind.dhuhr, DateTime(d.year, d.month, d.day, 12)),
  PrayerTime(PrayerKind.asr, DateTime(d.year, d.month, d.day, 15)),
  PrayerTime(PrayerKind.maghrib, DateTime(d.year, d.month, d.day, 18)),
  PrayerTime(PrayerKind.isha, DateTime(d.year, d.month, d.day, 19, 30)),
];

void main() {
  final first = _firstOfRamadan();

  test('before Fajr the next mark is suhoor ending', () {
    final m = nextRamadanMark(_day, DateTime(2027, 2, 1, 3));
    expect(m!.isIftar, isFalse);
    expect(m.time, DateTime(2027, 2, 1, 5));
  });

  test('between Fajr and Maghrib the next mark is iftar', () {
    final m = nextRamadanMark(_day, DateTime(2027, 2, 1, 12));
    expect(m!.isIftar, isTrue);
    expect(m.time, DateTime(2027, 2, 1, 18));
  });

  test('after Maghrib the next mark is tomorrow\'s suhoor end', () {
    final m = nextRamadanMark(_day, DateTime(2027, 2, 1, 21));
    expect(m!.isIftar, isFalse);
    expect(m.time, DateTime(2027, 2, 2, 5));
  });

  test('no times gives no mark', () {
    expect(nextRamadanMark((_) => const [], DateTime(2027, 2, 1)), isNull);
  });

  testWidgets('during Ramadan it shows the day number', (t) async {
    final now = DateTime(first.year, first.month, first.day + 4, 10);
    await t.pumpWidget(await _host(now));
    await t.pumpAndSettle();
    expect(find.text('Day 5 of Ramadan'), findsOneWidget);
    expect(find.textContaining('Eid al-Fitr'), findsOneWidget);
  });

  testWidgets('before Ramadan it says when it starts', (t) async {
    final now = DateTime(first.year, first.month, first.day - 3, 10);
    await t.pumpWidget(await _host(now));
    await t.pumpAndSettle();
    expect(find.text('Ramadan starts in 3 days'), findsOneWidget);
  });

  testWidgets('without a location it asks for one and invents no times', (
    t,
  ) async {
    final now = DateTime(first.year, first.month, first.day + 1, 10);
    await t.pumpWidget(await _host(now));
    await t.pumpAndSettle();
    expect(find.textContaining('Set your location'), findsOneWidget);
    expect(find.text('Suhoor ends (Fajr)'), findsNothing);
    expect(find.byKey(const ValueKey('ramadan-countdown')), findsNothing);
  });

  testWidgets('it always says the dates can differ by moon sighting', (
    t,
  ) async {
    await t.pumpWidget(
      await _host(DateTime(first.year, first.month, first.day)),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('moon sighting'), findsWidgets);
  });
}
