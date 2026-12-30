import 'dart:convert';
import 'dart:math';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_auto_plan.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_generation_store.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_planner.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';

final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

List<ContentRef> _ayat(int n) => [
  for (var i = 1; i <= n; i++) ContentRef(ContentKind.ayah, '2:$i'),
];

/// The same call the "Update Now" code makes to pick the next content.
List<PlanSlot> _advance({
  required DateTime now,
  required String current,
  required ContentMode mode,
  required List<ContentRef> ayah,
  required List<ContentRef> hadith,
  int seed = 1,
}) => buildPlan(
  from: now,
  slots: 1,
  rotation: RotationInterval.daily,
  mode: mode,
  ayahPool: ayah,
  hadithPool: hadith,
  recentContent: [current],
  backgrounds: const [],
  backgroundMode: BackgroundMode.fixed,
  seed: seed,
  recentWindow: 1,
  startsOverride: [now],
);

void main() {
  final now = DateTime(2026, 11, 23, 10, 0);

  group('Update Now content selection', () {
    test('never picks the current ayah when alternatives exist', () {
      final pool = _ayat(50);
      for (var seed = 0; seed < 300; seed++) {
        final r = _advance(
          now: now,
          current: 'ayah:2:7',
          mode: ContentMode.quran,
          ayah: pool,
          hadith: const [],
          seed: seed,
        );
        expect(r, hasLength(1));
        expect(r.first.content.key, isNot('ayah:2:7'), reason: 'seed $seed');
        expect(r.first.content.kind, ContentKind.ayah);
      }
    });

    test('different seeds reach different ayahs', () {
      final pool = _ayat(50);
      final keys = {
        for (var seed = 0; seed < 100; seed++)
          _advance(
            now: now,
            current: 'ayah:2:7',
            mode: ContentMode.quran,
            ayah: pool,
            hadith: const [],
            seed: seed,
          ).first.content.key,
      };
      expect(keys.length, greaterThan(5));
    });

    test('a single-item pool still returns it (caller must report it)', () {
      final r = _advance(
        now: now,
        current: 'ayah:2:1',
        mode: ContentMode.quran,
        ayah: _ayat(1),
        hadith: const [],
      );
      expect(r.first.content.key, 'ayah:2:1');
    });

    test('hadith mode with no hadith installed gives an empty result', () {
      final r = _advance(
        now: now,
        current: 'ayah:2:7',
        mode: ContentMode.hadith,
        ayah: _ayat(50),
        hadith: const [],
      );
      expect(r, isEmpty);
    });

    test('mixed mode with no hadith falls back to ayahs only', () {
      for (var seed = 0; seed < 50; seed++) {
        final r = _advance(
          now: now,
          current: 'ayah:2:7',
          mode: ContentMode.mixed,
          ayah: _ayat(50),
          hadith: const [],
          seed: seed,
        );
        expect(r.first.content.kind, ContentKind.ayah);
      }
    });

    test('quran mode with an empty pool gives an empty result', () {
      final r = _advance(
        now: now,
        current: 'ayah:2:7',
        mode: ContentMode.quran,
        ayah: const [],
        hadith: const [],
      );
      expect(r, isEmpty);
    });
  });

  group('allocation-free recent-content selection', () {
    test('excludes recent items whenever alternatives exist', () {
      final pool = _ayat(100);
      for (var seed = 0; seed < 100; seed++) {
        final chosen = chooseContentAvoidingRecent(
          pool: pool,
          avoid: {'ayah:2:1', 'ayah:2:2', 'ayah:2:50'},
          random: Random(seed),
        );
        expect(chosen, isNotNull);
        expect(
          {'ayah:2:1', 'ayah:2:2', 'ayah:2:50'},
          isNot(contains(chosen!.key)),
          reason: 'seed $seed',
        );
      }
    });

    test('falls back to the complete pool when every item is recent', () {
      final pool = _ayat(3);
      final chosen = chooseContentAvoidingRecent(
        pool: pool,
        avoid: {for (final item in pool) item.key},
        random: Random(7),
      );
      expect(pool, contains(chosen));
    });

    test('returns null for an empty pool', () {
      expect(
        chooseContentAvoidingRecent(
          pool: const [],
          avoid: const {},
          random: Random(1),
        ),
        isNull,
      );
    });
  });

  group('Normal planning stays deterministic', () {
    const lahore = PrayerSettings(latitude: 31.5497, longitude: 74.3436);
    AutoPlan plan(DateTime at, RotationInterval r) => planAutoGenerations(
      now: at,
      settings: WallpaperSettings(rotation: r),
      prayer: lahore,
      ayahPool: _ayat(286),
      hadithPool: const [],
      backgroundCandidates: const ['gradient:0', 'gradient:1', 'gradient:2'],
    );

    test('the same input gives the same plan', () {
      for (final r in [
        RotationInterval.byPrayer,
        RotationInterval.every12h,
        RotationInterval.daily,
        RotationInterval.weekly,
      ]) {
        final a = plan(now, r).generations;
        final b = plan(now, r).generations;
        expect(a.length, b.length, reason: r.name);
        for (var i = 0; i < a.length; i++) {
          expect(a[i].start, b[i].start);
          expect(a[i].content.key, b[i].content.key);
          expect(a[i].background, b[i].background);
        }
      }
    });

    test('manual rotation plans nothing', () {
      expect(plan(now, RotationInterval.manual).generations, isEmpty);
    });

    test('prayer rotation uses the five prayers only', () {
      final g = plan(now, RotationInterval.byPrayer).generations;
      // 5 prayers per day plus a midnight entry per day.
      expect(g.length, lessThanOrEqualTo(25));
      expect(g.length, greaterThanOrEqualTo(10));
    });
  });

  group('Generation store with a manual update', () {
    late Directory base;
    late Directory root;

    setUp(() {
      base = Directory.systemTemp.createTempSync('noor_adv_');
      root = Directory('${base.path}/noor_wallpaper');
    });
    tearDown(() {
      if (base.existsSync()) {
        base.deleteSync(recursive: true);
      }
    });

    WallpaperGenerationStore store() => WallpaperGenerationStore(
      root,
      staleAfter: const Duration(milliseconds: 400),
      heartbeatEvery: const Duration(milliseconds: 40),
      lockWait: const Duration(seconds: 5),
      pollEvery: const Duration(milliseconds: 10),
    );

    Future<String?> pub(WallpaperGenerationStore s, String tag) => s.publish(
      snapshotJson: '{"v":1,"dateKey":"2026-11-23","tag":"$tag"}',
      layer: _png,
      background: _png,
    );

    test('second publish gets a new id and becomes active', () async {
      final s = store();
      final a = await pub(s, 'first');
      final b = await pub(s, 'second');
      expect(a, isNotNull);
      expect(b, isNotNull);
      expect(b, isNot(a));
      final ptr = await s.readPointer();
      expect(ptr?['active'], b);
      expect(ptr?['previous'], a);
    });

    test('the previous generation stays on disk and loads', () async {
      final s = store();
      final a = await pub(s, 'first');
      await pub(s, 'second');
      expect(File('${root.path}/$a/manifest.json').existsSync(), isTrue);
      final active = await s.resolveActive(verifyHashes: true);
      expect(active, isNotNull);
      expect(active!.id, isNot(a));
    });

    test('a damaged active pointer falls back safely', () async {
      final s = store();
      final a = await pub(s, 'first');
      File('${root.path}/active.json').writeAsStringSync('{not json');
      final g = await s.resolveActive();
      expect(g, isNotNull);
      expect(g!.id, a);
    });

    test(
      'an invalid snapshot publishes nothing and keeps the active one',
      () async {
        final s = store();
        final a = await pub(s, 'first');
        final bad = await s.publish(snapshotJson: 'nope', layer: _png);
        expect(bad, isNull);
        expect((await s.readPointer())?['active'], a);
      },
    );
  });
}
