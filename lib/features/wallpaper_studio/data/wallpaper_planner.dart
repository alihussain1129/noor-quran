import 'dart:math';

import 'wallpaper_settings.dart';

enum ContentKind { ayah, hadith }

/// A pointer to one verified item. The text itself is always loaded from the
/// installed source at the time it is drawn, never stored here.
class ContentRef {
  const ContentRef(this.kind, this.id);

  final ContentKind kind;

  /// Ayah: '2:255'. Hadith: the source's own hadith id.
  final String id;

  String get key => '${kind.name}:$id';

  @override
  bool operator ==(Object other) => other is ContentRef && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

class PlanSlot {
  const PlanSlot({
    required this.start,
    required this.content,
    required this.background,
  });

  /// Local time at which this slot begins.
  final DateTime start;
  final ContentRef content;
  final String background;
}

/// Local start times of the slots, beginning with the one that contains
/// [from]. Built from calendar fields, so daylight saving never skips a day.
List<DateTime> slotStarts(DateTime from, int count, RotationInterval r) {
  switch (r) {
    case RotationInterval.manual:
    case RotationInterval.byPrayer:
      return [DateTime(from.year, from.month, from.day)];
    case RotationInterval.every12h:
      final j0 = from.hour >= 12 ? 1 : 0;
      return [
        for (var i = 0; i < count; i++)
          DateTime(
            from.year,
            from.month,
            from.day + (i + j0) ~/ 2,
            ((i + j0) % 2) * 12,
          ),
      ];
    case RotationInterval.daily:
      return [
        for (var i = 0; i < count; i++)
          DateTime(from.year, from.month, from.day + i),
      ];
    case RotationInterval.weekly:
      final monday = from.day - (from.weekday - 1);
      return [
        for (var i = 0; i < count; i++)
          DateTime(from.year, from.month, monday + 7 * i),
      ];
  }
}

/// Selects uniformly from items not present in [avoid], falling back to the
/// complete pool when every item is recent. Scans the source instead of
/// allocating a filtered copy of a potentially large Quran/Hadith pool.
ContentRef? chooseContentAvoidingRecent({
  required List<ContentRef> pool,
  required Set<String> avoid,
  required Random random,
}) {
  if (pool.isEmpty) return null;

  var eligibleCount = 0;
  for (final candidate in pool) {
    if (!avoid.contains(candidate.key)) eligibleCount++;
  }
  if (eligibleCount == 0) {
    return pool[random.nextInt(pool.length)];
  }

  var target = random.nextInt(eligibleCount);
  for (final candidate in pool) {
    if (avoid.contains(candidate.key)) continue;
    if (target == 0) return candidate;
    target--;
  }
  return null;
}

/// Returns the next background in the user's selected sequence.
/// If [current] is not in the current candidate list, starts at the first item.
String nextSequentialBackground(List<String> backgrounds, String? current) {
  if (backgrounds.isEmpty) return current ?? 'gradient:0';
  final index = current == null ? -1 : backgrounds.indexOf(current);
  return backgrounds[(index + 1) % backgrounds.length];
}

/// A prepared generation may be reused during sequential rotation only
/// when its background is exactly the next item after the visible one.
bool canReuseSequentialBackground({
  required BackgroundMode mode,
  required List<String> backgrounds,
  required String? current,
  required String prepared,
}) =>
    mode != BackgroundMode.sequential ||
    prepared == nextSequentialBackground(backgrounds, current);

/// Builds the upcoming schedule. The same inputs always give the same plan.
/// Recent items are avoided; if the chosen kind of content has no source at
/// all, the plan is empty rather than quietly using something else.
List<PlanSlot> buildPlan({
  required DateTime from,
  required int slots,
  required RotationInterval rotation,
  required ContentMode mode,
  required List<ContentRef> ayahPool,
  required List<ContentRef> hadithPool,
  required List<String> recentContent,
  required List<String> backgrounds,
  required BackgroundMode backgroundMode,
  String? fixedBackground,
  String? lastBackground,
  int seed = 0,
  int recentWindow = 200,
  List<DateTime>? startsOverride,
}) {
  final starts = startsOverride ?? slotStarts(from, slots, rotation);
  final recent = [...recentContent];
  final out = <PlanSlot>[];
  var prevBg = lastBackground;

  for (final start in starts) {
    final slotSeed =
        (seed * 1000003 +
            ((start.year * 12 + start.month) * 31 + start.day) * 24 +
            start.hour) &
        0x7fffffff;
    final r = Random(slotSeed);

    final ContentKind kind;
    switch (mode) {
      case ContentMode.quran:
        kind = ContentKind.ayah;
      case ContentMode.hadith:
        kind = ContentKind.hadith;
      case ContentMode.mixed:
        if (ayahPool.isEmpty) {
          kind = ContentKind.hadith;
        } else if (hadithPool.isEmpty) {
          kind = ContentKind.ayah;
        } else {
          kind = r.nextBool() ? ContentKind.ayah : ContentKind.hadith;
        }
    }
    final pool = kind == ContentKind.ayah ? ayahPool : hadithPool;
    if (pool.isEmpty) return const [];

    final window = min(recentWindow, pool.length - 1).clamp(0, recentWindow);
    final avoid = recent.take(window).toSet();

    // Count eligible items first, then select the same random index by
    // scanning the source pool. This preserves the old deterministic choice
    // while avoiding a temporary filtered list for every scheduled slot.
    var freshCount = 0;
    for (final candidate in pool) {
      if (!avoid.contains(candidate.key)) {
        freshCount++;
      }
    }
    final ContentRef chosen;
    if (freshCount == 0) {
      chosen = pool[r.nextInt(pool.length)];
    } else {
      var target = r.nextInt(freshCount);
      ContentRef? selected;
      for (final candidate in pool) {
        if (avoid.contains(candidate.key)) continue;
        if (target == 0) {
          selected = candidate;
          break;
        }
        target--;
      }
      chosen = selected!;
    }
    recent.insert(0, chosen.key);

    final String bg;
    if (backgrounds.isEmpty) {
      bg = fixedBackground ?? 'gradient:0';
    } else {
      switch (backgroundMode) {
        case BackgroundMode.fixed:
          bg = fixedBackground ?? backgrounds.first;
        case BackgroundMode.sequential:
          final i = prevBg == null ? -1 : backgrounds.indexOf(prevBg);
          bg = backgrounds[(i + 1) % backgrounds.length];
        case BackgroundMode.random:
          // Select by index without allocating a filtered background list.
          // Counting and scanning preserve the old list order and weighting,
          // including duplicate entries and the all-equal fallback.
          var alternativeCount = 0;
          for (final candidate in backgrounds) {
            if (candidate != prevBg) alternativeCount++;
          }
          final useAlternatives = alternativeCount > 0;
          var target = r.nextInt(
            useAlternatives ? alternativeCount : backgrounds.length,
          );
          var selected = backgrounds.first;
          for (final candidate in backgrounds) {
            if (useAlternatives && candidate == prevBg) continue;
            if (target == 0) {
              selected = candidate;
              break;
            }
            target--;
          }
          bg = selected;
      }
    }
    prevBg = bg;
    out.add(PlanSlot(start: start, content: chosen, background: bg));
  }
  return out;
}
