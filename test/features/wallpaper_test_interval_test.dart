import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_auto_plan.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_planner.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';

void main() {
  test('one-minute custom interval stays active across its rolling plan', () {
    final now = DateTime(2026, 12, 30, 12, 0, 30);
    final plan = planAutoGenerations(
      now: now,
      settings: const WallpaperSettings().copyWith(
        rotation: RotationInterval.daily,
        customIntervalEnabled: true,
        customIntervalMinutes: 1,
      ),
      prayer: const PrayerSettings(),
      ayahPool: const [ContentRef(ContentKind.ayah, '1:1')],
      hadithPool: const [],
      backgroundCandidates: const ['builtin:mosques:001'],
      days: 2,
    );

    expect(plan.generations, hasLength(WallpaperSettings.maximumCustomSlots));
    expect(plan.generations.first.start, DateTime(2026, 12, 30, 12));
    expect(plan.generations.last.start, DateTime(2026, 12, 30, 13, 11));
    expect(plan.coversUntil, DateTime(2026, 12, 30, 13, 12));
  });

  test('three-day custom interval keeps its original anchor across refreshes', () {
    final anchor = DateTime(2026, 12, 30, 10, 30);
    final settings = const WallpaperSettings().copyWith(
      rotation: RotationInterval.daily,
      customIntervalEnabled: true,
      customIntervalMinutes: 3 * 24 * 60,
      customIntervalAnchorMillis: anchor.millisecondsSinceEpoch,
    );
    AutoPlan planAt(DateTime now) => planAutoGenerations(
      now: now,
      settings: settings,
      prayer: const PrayerSettings(),
      ayahPool: const [ContentRef(ContentKind.ayah, '1:1')],
      hadithPool: const [],
      backgroundCandidates: const ['builtin:mosques:001'],
      days: 3,
    );

    final first = planAt(DateTime(2026, 12, 30, 11));
    final refreshed = planAt(DateTime(2027, 1, 1, 22));
    final atNextChange = planAt(DateTime(2027, 1, 2, 10, 30));

    expect(first.generations.first.start, anchor);
    expect(refreshed.generations.first.start, anchor);
    expect(
      refreshed.generations.first.content.key,
      first.generations.first.content.key,
    );
    expect(
      refreshed.generations.first.background,
      first.generations.first.background,
    );
    expect(
      refreshed.generations.any(
        (generation) => generation.start == DateTime(2027, 1, 2, 10, 30),
      ),
      isTrue,
    );
    expect(refreshed.coversUntil, DateTime(2027, 1, 5, 10, 30));
    expect(atNextChange.generations.first.start, DateTime(2027, 1, 2, 10, 30));
  });

  test('custom interval works when normal rotation is manual', () {
    final plan = planAutoGenerations(
      now: DateTime(2026, 12, 30, 12),
      settings: const WallpaperSettings().copyWith(
        rotation: RotationInterval.manual,
        customIntervalEnabled: true,
        customIntervalMinutes: 5,
      ),
      prayer: const PrayerSettings(),
      ayahPool: const [ContentRef(ContentKind.ayah, '1:1')],
      hadithPool: const [],
      backgroundCandidates: const ['builtin:mosques:001'],
      days: 1,
    );
    expect(plan.generations, hasLength(WallpaperSettings.maximumCustomSlots));
    expect(plan.generations[1].start, DateTime(2026, 12, 30, 12, 5));
  });
}
