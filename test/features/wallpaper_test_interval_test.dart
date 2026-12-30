import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_auto_plan.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_planner.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';

void main() {
  test('one-minute test is capped then returns to normal daily schedule', () {
    final now = DateTime(2026, 12, 30, 12, 0, 30);
    final plan = planAutoGenerations(
      now: now,
      settings: const WallpaperSettings().copyWith(
        rotation: RotationInterval.daily,
        testIntervalEnabled: true,
        testIntervalMinutes: 1,
      ),
      prayer: const PrayerSettings(),
      ayahPool: const [ContentRef(ContentKind.ayah, '1:1')],
      hadithPool: const [],
      backgroundCandidates: const ['builtin:mosques:001'],
      days: 2,
    );

    final testSlots = plan.generations
        .where((slot) => slot.start.isBefore(DateTime(2026, 12, 30, 12, 11)))
        .toList();
    expect(testSlots, hasLength(11));
    for (var i = 0; i < testSlots.length; i++) {
      expect(
        testSlots[i].start,
        DateTime(2026, 12, 30, 12, i),
      );
    }
    expect(
      plan.generations.any(
        (slot) => slot.start == DateTime(2026, 12, 31),
      ),
      isTrue,
    );
  });

  test('test interval is supported when normal rotation is manual', () {
    final plan = planAutoGenerations(
      now: DateTime(2026, 12, 30, 12),
      settings: const WallpaperSettings().copyWith(
        rotation: RotationInterval.manual,
        testIntervalEnabled: true,
        testIntervalMinutes: 1,
      ),
      prayer: const PrayerSettings(),
      ayahPool: const [ContentRef(ContentKind.ayah, '1:1')],
      hadithPool: const [],
      backgroundCandidates: const ['builtin:mosques:001'],
      days: 1,
    );
    expect(
      plan.generations.where(
        (slot) => slot.start.isBefore(DateTime(2026, 12, 30, 12, 11)),
      ),
      hasLength(11),
    );
  });
}