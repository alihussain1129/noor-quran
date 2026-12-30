import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/prayer/data/prayer_calc.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_auto_plan.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_planner.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_occasion.dart';
import 'package:noor/features/wallpaper_studio/data/hijri.dart';

const _lahore = PrayerSettings(latitude: 31.5497, longitude: 74.3436);

const _testHadithIds = [
  '1901',
  '1902',
  '2017',
  '2018',
  '952',
  '953',
  '968',
  '2002',
  '2004',
];

const _scenes = [
  'gradient:0',
  'gradient:1',
  'gradient:2',
  'gradient:14',
  'gradient:13',
  'gradient:21',
  'gradient:29',
  'gradient:19',
  'gradient:40',
  'gradient:41',
  'gradient:45',
  'gradient:49',
  'gradient:51',
  'gradient:52',
  'gradient:53',
  'gradient:56',
  'gradient:58',
  'gradient:59',
  'gradient:61',
  'gradient:62',
  'gradient:63',
];

List<ContentRef> _ayat() => [
  for (var i = 1; i <= 286; i++) ContentRef(ContentKind.ayah, '2:$i'),
];

AutoPlan _plan(
  DateTime now, {
  RotationInterval rotation = RotationInterval.byPrayer,
  PrayerSettings prayer = _lahore,
  ContentMode mode = ContentMode.quran,
  int hadiths = 0,
}) => planAutoGenerations(
  now: now,
  settings: WallpaperSettings(rotation: rotation, contentMode: mode),
  prayer: prayer,
  ayahPool: _ayat(),
  hadithPool: [
    for (var i = 0; i < hadiths; i++)
      ContentRef(
        ContentKind.hadith,
        i < _testHadithIds.length ? _testHadithIds[i] : 'h:${i + 1}',
      ),
  ],
  backgroundCandidates: _scenes,
);

void main() {
  final morning = DateTime(2026, 11, 22, 10, 30);

  test('prayer times: one wallpaper is showing now and the rest follow', () {
    final plan = _plan(morning);
    final g = plan.generations;
    expect(g.length, greaterThanOrEqualTo(10));
    expect(g.first.start.isAfter(morning), isFalse);
    expect(g[1].start.isAfter(morning), isTrue);
    for (var i = 1; i < g.length; i++) {
      expect(g[i].start.isAfter(g[i - 1].start), isTrue, reason: 'order $i');
    }
  });

  test('all five prayer timestamps activate their own latest scheduled slot', () {
    final day = DateTime(2026, 11, 22);
    final plan = _plan(DateTime(day.year, day.month, day.day, 0, 1));
    final prayers = prayerTimesFor(_lahore, day)
        .where((time) => time.isPrayer)
        .toList();
    final prayerSlots = plan.generations
        .where((generation) => prayers.any((time) => time.time == generation.start))
        .toList();

    expect(prayers, hasLength(5));
    expect(prayerSlots, hasLength(5));
    for (var i = 0; i < prayers.length; i++) {
      expect(prayerSlots[i].start, prayers[i].time);
    }

    // Android selects the last slot whose start is not after the current
    // time. This also verifies catch-up after one or more missed transitions.
    for (final prayer in prayers) {
      final afterTransition = prayer.time.add(const Duration(seconds: 1));
      final active = plan.generations
          .where((generation) => !generation.start.isAfter(afterTransition))
          .last;
      expect(active.start, prayer.time, reason: prayer.kind.name);
    }

    final afterMissedTransitions = DateTime(day.year, day.month, day.day, 23, 59);
    final caughtUp = plan.generations
        .where((generation) =>
            !generation.start.isAfter(afterMissedTransitions))
        .last;
    expect(caughtUp.start, prayers.last.time);
    expect(
      prayerSlots.map((generation) => generation.content.key).toSet(),
      hasLength(5),
    );
    expect(
      prayerSlots.map((generation) => generation.background).toSet(),
      hasLength(5),
    );
  });

  test('planning again later gives the same wallpaper for the same slot', () {
    final a = _plan(morning).generations;
    final b = _plan(DateTime(2026, 11, 22, 13, 45)).generations;
    var common = 0;
    for (final y in b) {
      for (final x in a) {
        if (x.start == y.start) {
          common++;
          expect(x.content.key, y.content.key);
          expect(x.background, y.background);
        }
      }
    }
    expect(common, greaterThanOrEqualTo(3));
  });

  test('each prayer uses its own scene', () {
    final used = _plan(morning).generations.map((g) => g.background).toSet();
    expect(used, containsAll(prayerSceneIds.values));
  });

  test('without a location it falls back to every 12 hours and says so', () {
    final plan = _plan(morning, prayer: const PrayerSettings());
    expect(plan.rotation, RotationInterval.every12h);
    expect(plan.note, isNotNull);
    expect(plan.generations, isNotEmpty);
  });

  test('manual rotation schedules nothing', () {
    expect(
      _plan(morning, rotation: RotationInterval.manual).generations,
      isEmpty,
    );
  });

  test('custom interval overrides manual rotation and schedules exact times', () {
    final now = DateTime(2026, 11, 22, 10, 30, 42);
    final plan = planAutoGenerations(
      now: now,
      settings: const WallpaperSettings(
        rotation: RotationInterval.manual,
        customIntervalEnabled: true,
        customIntervalMinutes: 37,
      ),
      prayer: _lahore,
      ayahPool: _ayat(),
      hadithPool: const [],
      backgroundCandidates: _scenes,
    );

    expect(plan.generations, isNotEmpty);
    expect(plan.generations.first.start, DateTime(2026, 11, 22, 10, 30));
    final customSlots = plan.generations
        .where(
          (generation) =>
              generation.start.difference(DateTime(2026, 11, 22, 10, 30))
                  .inMinutes %
              37 ==
              0,
        )
        .toList();
    expect(customSlots, isNotEmpty);
    for (var i = 1; i < customSlots.length; i++) {
      expect(
        customSlots[i].start.difference(customSlots[i - 1].start),
        const Duration(minutes: 37),
      );
    }
    // Midnight date refreshes preserve the current content and are
    // intentionally additional to the user's custom change interval.
  });

  test('hadith only with no hadith gives an empty plan and a reason', () {
    final plan = _plan(morning, mode: ContentMode.hadith);
    expect(plan.generations, isEmpty);
    expect(plan.note, isNotNull);
  });

  test('daily rotation gives one wallpaper per day', () {
    final plan = _plan(morning, rotation: RotationInterval.daily);
    expect(plan.generations, hasLength(3));
  });

  test('manual wallpaper content pool preserves Ramadan-only references', () {
    final slot = DateTime(2027, 2, 8, 4);
    final ayahs = contentPoolForWallpaperSlot(
      slot: slot,
      prayer: _lahore,
      hijriOffset: 0,
      kind: ContentKind.ayah,
      ayahPool: _ayat(),
      hadithPool: const [],
    );
    expect(ayahs.map((item) => item.id).toSet(), {'2:183', '2:185'});

    final hadiths = contentPoolForWallpaperSlot(
      slot: slot,
      prayer: _lahore,
      hijriOffset: 0,
      kind: ContentKind.hadith,
      ayahPool: _ayat(),
      hadithPool: [
        for (final id in _testHadithIds)
          ContentRef(ContentKind.hadith, id),
      ],
    );
    expect(hadiths.map((item) => item.id).toSet(), {'1901', '1902'});
  });

  test('ordinary-day manual wallpaper pool keeps the selected full source', () {
    final ayahs = _ayat();
    final result = contentPoolForWallpaperSlot(
      slot: DateTime(2026, 11, 22, 10, 30),
      prayer: _lahore,
      hijriOffset: 0,
      kind: ContentKind.ayah,
      ayahPool: ayahs,
      hadithPool: const [],
    );
    expect(result, same(ayahs));
  });

  test('Ramadan uses occasion-themed backgrounds at every scheduled change', () {
    final plan = _plan(
      DateTime(2027, 2, 8, 4),
      rotation: RotationInterval.byPrayer,
      mode: ContentMode.quran,
      hadiths: 30,
    );
    const ramadanScenes = {
      'gradient:41',
      'gradient:61',
      'gradient:62',
      'gradient:53',
    };
    expect(plan.generations, isNotEmpty);
    expect(
      plan.generations.every((generation) =>
          ramadanScenes.contains(generation.background)),
      isTrue,
    );
  });

  test('Ramadan overrides Quran-only and alternates one source per slot', () {
    final ramadanStart = DateTime(2027, 2, 8);
    final h = hijriFromGregorian(ramadanStart);
    final occasion = wallpaperOccasionFor(h);
    expect(occasion?.kind, WallpaperOccasionKind.ramadan);
    final plan = _plan(
      ramadanStart,
      rotation: RotationInterval.every12h,
      mode: ContentMode.quran,
      hadiths: 30,
    );
    expect(plan.generations, isNotEmpty);
    expect(plan.generations.map((g) => g.content.kind).toSet(), hasLength(2));
    for (final generation in plan.generations) {
      final h = hijriFromGregorian(generation.start);
      if (h.month == 9) {
        expect(
          generation.content.kind,
          isIn([ContentKind.ayah, ContentKind.hadith]),
        );
      }
    }
  });

  test('occasion falls back to its Quran verses when Hadith is unavailable', () {
    final plan = _plan(
      DateTime(2027, 2, 8, 4),
      rotation: RotationInterval.byPrayer,
      mode: ContentMode.hadith,
    );
    expect(plan.generations, isNotEmpty);
    expect(
      plan.generations.every((g) => g.content.kind == ContentKind.ayah),
      isTrue,
    );
    expect(
      plan.generations.every((g) => ['2:183', '2:185'].contains(g.content.id)),
      isTrue,
    );
  });

  test('occasion overrides Hadith-only and changes at each prayer slot', () {
    final ramadanStart = DateTime(2027, 2, 8, 4);
    final plan = _plan(
      ramadanStart,
      rotation: RotationInterval.byPrayer,
      mode: ContentMode.hadith,
      hadiths: 30,
    );
    final ramadanSlots = plan.generations.where((g) {
      final h = hijriFromGregorian(g.start);
      return h.month == 9;
    }).toList();
    expect(ramadanSlots.length, greaterThanOrEqualTo(5));
    expect(ramadanSlots.map((g) => g.content.kind).toSet(), hasLength(2));
    expect(
      ramadanSlots.every(
        (g) =>
            g.content.kind == ContentKind.ayah ||
            g.content.kind == ContentKind.hadith,
      ),
      isTrue,
    );
  });

  test('Eid al-Fitr overrides Quran-only for every prayer slot that day', () {
    DateTime? eid;
    for (var i = 0; i < 400; i++) {
      final day = DateTime(2027, 1, 1 + i);
      final h = hijriFromGregorian(day);
      if (h.month == 10 && h.day == 1) {
        eid = day;
        break;
      }
    }
    expect(eid, isNotNull);
    final plan = _plan(
      DateTime(eid!.year, eid.month, eid.day, 4),
      rotation: RotationInterval.byPrayer,
      mode: ContentMode.quran,
      hadiths: 30,
    );
    final eidSlots = plan.generations.where((g) {
      final h = hijriFromGregorian(g.start);
      return h.month == 10 &&
          h.day == 1 &&
          g.start.year == eid!.year &&
          g.start.month == eid.month &&
          g.start.day == eid.day &&
          g.start.hour != 0;
    }).toList();
    // Midnight entries refresh the date display without representing an
    // additional prayer-time content change.
    expect(eidSlots, hasLength(5));
    expect(eidSlots.map((g) => g.content.kind).toSet(), hasLength(2));
  });

  test('Eid occasion starts at Maghrib on the preceding civil day', () {
    DateTime? eid;
    for (var i = 0; i < 400; i++) {
      final day = DateTime(2027, 1, 1 + i);
      final h = hijriFromGregorian(day);
      if (h.month == 10 && h.day == 1) {
        eid = day;
        break;
      }
    }
    expect(eid, isNotNull);
    final eve = DateTime(eid!.year, eid.month, eid.day - 1);
    final maghrib = prayerTimesFor(_lahore, eve).firstWhere(
      (time) => time.kind == PrayerKind.maghrib,
    );
    final plan = _plan(
      DateTime(eve.year, eve.month, eve.day, 12),
      rotation: RotationInterval.byPrayer,
      mode: ContentMode.quran,
      hadiths: 30,
    );
    final atMaghrib = plan.generations.firstWhere(
      (generation) => generation.start == maghrib.time,
    );
    expect(
      atMaghrib.content.key,
      anyOf('ayah:2:185', 'hadith:952', 'hadith:953'),
    );
  });

  test('occasion slot choice is stable when planning later in the day', () {
    final first = DateTime(2027, 2, 8, 5);
    final earlier = _plan(
      first,
      rotation: RotationInterval.byPrayer,
      mode: ContentMode.quran,
      hadiths: 30,
    ).generations;
    final later = _plan(
      DateTime(2027, 2, 8, 14),
      rotation: RotationInterval.byPrayer,
      mode: ContentMode.quran,
      hadiths: 30,
    ).generations;
    for (final current in later) {
      final same = earlier.where((g) => g.start == current.start);
      if (same.isNotEmpty) {
        expect(same.first.content.key, current.content.key);
      }
    }
  });

  test('occasion Hadith pools contain only verified related Bukhari IDs', () {
    final ramadan = wallpaperOccasionFor(
      hijriFromGregorian(DateTime(2027, 2, 8)),
    )!;
    final source = [
      for (final id in [
        '1901',
        '1902',
        '953',
        '2017',
        '2002',
        '2004',
        '1',
      ])
        ContentRef(ContentKind.hadith, id),
    ];
    expect(
      occasionAwareHadithPool(ramadan, source).map((e) => e.id).toSet(),
      {'1901', '1902'},
    );

    final ashura = wallpaperOccasionFor(const HijriDate(1448, 1, 10))!;
    expect(
      occasionAwareHadithPool(ashura, source).map((e) => e.id).toSet(),
      {'2002', '2004'},
    );

    final shabEBarat =
        wallpaperOccasionFor(const HijriDate(1448, 8, 15))!;
    expect(
      occasionAwareHadithPool(shabEBarat, source),
      isEmpty,
    );
  });

  test('Ramadan Quran pool is limited to fasting and Ramadan guidance verses', () {
    final occasion = wallpaperOccasionFor(
      hijriFromGregorian(DateTime(2027, 2, 8)),
    )!;
    final pool = [
      const ContentRef(ContentKind.ayah, '2:183'),
      const ContentRef(ContentKind.ayah, '2:185'),
      const ContentRef(ContentKind.ayah, '1:1'),
    ];
    expect(
      occasionAwareAyahPool(occasion, pool).map((e) => e.id).toSet(),
      {'2:183', '2:185'},
    );
  });

  test('ordinary dates preserve the saved Quran-only preference', () {
    final ordinary = DateTime(2026, 11, 22);
    expect(wallpaperOccasionFor(hijriFromGregorian(ordinary)), isNull);
    final plan = _plan(ordinary, mode: ContentMode.quran);
    expect(plan.generations.every((g) => g.content.kind == ContentKind.ayah), isTrue);
  });

  test('ordinary dates retain the saved Hadith-only preference', () {
    final ordinary = DateTime(2026, 11, 22);
    final plan = _plan(
      ordinary,
      mode: ContentMode.hadith,
      hadiths: 30,
    );
    expect(plan.generations, isNotEmpty);
    expect(
      plan.generations.every((g) => g.content.kind == ContentKind.hadith),
      isTrue,
    );
  });

  test('Shab-e-Barat is labelled as a disputed community observance', () {
    final date = DateTime(2027, 1, 24);
    HijriDate? shaban15;
    for (var i = -40; i <= 40; i++) {
      final h = hijriFromGregorian(DateTime(date.year, date.month, date.day + i));
      if (h.month == 8 && h.day == 15) {
        shaban15 = h;
        break;
      }
    }
    expect(shaban15, isNotNull);
    final occasion = wallpaperOccasionFor(shaban15!);
    expect(occasion?.kind, WallpaperOccasionKind.shabEBarat);
    expect(occasion?.isDisputedObservance, isTrue);
  });

  test('personal images enter the next sequential wallpaper slots first', () {
    final plan = planAutoGenerations(
      now: morning,
      settings: const WallpaperSettings(
        rotation: RotationInterval.byPrayer,
        backgroundMode: BackgroundMode.sequential,
      ),
      prayer: _lahore,
      ayahPool: _ayat(),
      hadithPool: const [],
      backgroundCandidates: const ['photo:personal-one', 'gradient:0'],
    );
    expect(plan.generations.length, greaterThan(1));
    expect(
      plan.generations.map((generation) => generation.background).toSet(),
      containsAll(['photo:personal-one', 'gradient:0']),
    );
  });

}
