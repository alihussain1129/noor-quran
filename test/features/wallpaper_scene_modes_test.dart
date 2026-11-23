import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadith_store.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';
import 'package:noor/features/wallpaper_studio/data/hadith_db_source.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_auto_plan.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_planner.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _lahore = PrayerSettings(latitude: 31.5497, longitude: 74.3436);

const _scenes = [
  'gradient:0',
  'gradient:1',
  'gradient:2',
  'gradient:14',
  'gradient:13',
  'gradient:21',
  'gradient:29',
  'gradient:19',
];

List<ContentRef> _ayat() => [
  for (var i = 1; i <= 286; i++) ContentRef(ContentKind.ayah, '2:$i'),
];

AutoPlan _plan(
  DateTime now, {
  required RotationInterval rotation,
  BackgroundMode mode = BackgroundMode.fixed,
  String backgroundId = 'gradient:2',
  bool prayerScenes = true,
  ContentMode content = ContentMode.quran,
  List<ContentRef> hadith = const [],
  int days = 3,
}) => planAutoGenerations(
  now: now,
  settings: WallpaperSettings(
    rotation: rotation,
    backgroundMode: mode,
    backgroundId: backgroundId,
    contentMode: content,
  ),
  prayer: _lahore,
  ayahPool: _ayat(),
  hadithPool: hadith,
  backgroundCandidates: _scenes,
  prayerScenes: prayerScenes,
  days: days,
);

/// Sorted by start, with the extra midnight entries (same content as the
/// entry before them) folded away.
List<AutoGeneration> _changes(AutoPlan p) {
  final g = [...p.generations]..sort((a, b) => a.start.compareTo(b.start));
  final out = <AutoGeneration>[];
  for (final e in g) {
    if (out.isEmpty || out.last.content.key != e.content.key) out.add(e);
  }
  return out;
}

Future<HadithStore> _store(Directory dir, Map<String, String> meta) async {
  final path = '${dir.path}/h.db';
  final db = await databaseFactoryFfi.openDatabase(path);
  await db.execute(
    'CREATE TABLE hadith(id TEXT PRIMARY KEY, sort REAL NOT NULL, book INTEGER, '
    'hno INTEGER, book_source TEXT, ar TEXT NOT NULL, ar_search TEXT NOT NULL)',
  );
  await db.execute(
    'CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  );
  await db.insert('hadith', {
    'id': '1',
    'sort': 1.0,
    'book': 1,
    'hno': 1,
    'book_source': 'reference',
    'ar': 'x',
    'ar_search': 'x',
  });
  for (final e in meta.entries) {
    await db.insert('meta', {'key': e.key, 'value': e.value});
  }
  await db.close();
  return (await HadithStore.open(path, factory: databaseFactoryFfi))!;
}

void main() {
  sqfliteFfiInit();
  final now = DateTime(2026, 11, 23, 10, 30);

  group('scene modes', () {
    test('fixed: every wallpaper uses the chosen scene', () {
      final p = _plan(now, rotation: RotationInterval.daily);
      expect(p.generations, isNotEmpty);
      expect(p.generations.map((g) => g.background).toSet(), {'gradient:2'});
    });

    test('fixed with an unknown scene id falls back to gradient:0', () {
      final p = _plan(
        now,
        rotation: RotationInterval.daily,
        backgroundId: 'nonsense',
      );
      expect(p.generations.map((g) => g.background).toSet(), {'gradient:0'});
    });

    test('sequential: each new wallpaper moves one scene along', () {
      final c = _changes(
        _plan(
          now,
          rotation: RotationInterval.daily,
          mode: BackgroundMode.sequential,
          days: 5,
        ),
      );
      expect(c.length, greaterThanOrEqualTo(3));
      for (var i = 1; i < c.length; i++) {
        final a = _scenes.indexOf(c[i - 1].background);
        final b = _scenes.indexOf(c[i].background);
        expect(a, isNonNegative);
        expect(b, (a + 1) % _scenes.length, reason: 'step $i');
      }
    });

    test('random: only listed scenes, same result when planned again', () {
      final a = _plan(
        now,
        rotation: RotationInterval.every12h,
        mode: BackgroundMode.random,
      );
      final b = _plan(
        now,
        rotation: RotationInterval.every12h,
        mode: BackgroundMode.random,
      );
      expect(
        a.generations.map((g) => g.background).toList(),
        b.generations.map((g) => g.background).toList(),
      );
      for (final g in a.generations) {
        expect(_scenes, contains(g.background));
      }
    });

    test('scene follows prayer off: the chosen mode applies to prayers', () {
      final p = _plan(
        now,
        rotation: RotationInterval.byPrayer,
        prayerScenes: false,
      );
      expect(p.generations.map((g) => g.background).toSet(), {'gradient:2'});
    });
  });

  group('rotation lengths', () {
    test('every 12 hours: content changes 12 hours apart', () {
      final c = _changes(_plan(now, rotation: RotationInterval.every12h));
      expect(c.length, greaterThanOrEqualTo(3));
      for (var i = 1; i < c.length; i++) {
        expect(
          c[i].start.difference(c[i - 1].start),
          const Duration(hours: 12),
          reason: 'step $i',
        );
      }
    });

    test('weekly changes content far less often than daily', () {
      final weekly = _changes(_plan(now, rotation: RotationInterval.weekly));
      final daily = _changes(_plan(now, rotation: RotationInterval.daily));
      expect(weekly.length, lessThanOrEqualTo(2));
      expect(daily.length, greaterThan(weekly.length));
    });

    test('planning again gives identical content and scenes', () {
      List<String> flat(AutoPlan p) => [
        for (final g in p.generations)
          '${g.start.millisecondsSinceEpoch}|${g.content.key}|${g.background}',
      ];
      for (final r in RotationInterval.values) {
        final x = flat(_plan(now, rotation: r, mode: BackgroundMode.random));
        final y = flat(_plan(now, rotation: r, mode: BackgroundMode.random));
        expect(x, y, reason: r.name);
      }
    });
  });

  group('hadith eligibility reaches the plan', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('noor_scene_'));
    tearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('a fixture gives no pool, so a hadith-only plan is empty', () async {
      final s = await _store(dir, {
        'collection': 'TEST FIXTURE (not hadith)',
        'termsConfirmed': 'true',
      });
      final lib = await libraryFromStore(s);
      expect(lib, isNull);
      final pool = lib?.poolFor(TranslationLang.urdu) ?? <ContentRef>[];
      final p = _plan(
        now,
        rotation: RotationInterval.daily,
        content: ContentMode.hadith,
        hadith: pool,
      );
      expect(p.generations, isEmpty);
      expect(p.note, isNotNull);
      await s.close();
    });

    test('a verified database feeds the pool and the plan', () async {
      final s = await _store(dir, {
        'collection': 'Sahih al-Bukhari',
        'kind': 'verified',
        'termsConfirmed': 'true',
      });
      final lib = (await libraryFromStore(s))!;
      final pool = lib.poolFor(TranslationLang.urdu);
      expect(pool, isNotEmpty);
      final p = _plan(
        now,
        rotation: RotationInterval.daily,
        content: ContentMode.hadith,
        hadith: pool,
      );
      expect(p.generations, isNotEmpty);
      await s.close();
    });
  });
}
