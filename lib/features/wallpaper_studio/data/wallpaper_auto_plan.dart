import 'dart:math';

import '../../prayer/data/prayer_calc.dart';
import '../../prayer/data/prayer_settings.dart';
import 'wallpaper_backgrounds.dart';
import 'hijri.dart';
import 'wallpaper_occasion.dart';
import 'wallpaper_planner.dart';
import 'wallpaper_settings.dart';

/// The five prayers in order. Sunrise is not a prayer.
const autoPrayers = <PrayerKind>[
  PrayerKind.fajr,
  PrayerKind.dhuhr,
  PrayerKind.asr,
  PrayerKind.maghrib,
  PrayerKind.isha,
];

/// The scene each prayer prefers. It is used only if the scene stays readable
/// with the chosen text colour; otherwise another readable scene is used.
const prayerSceneIds = <PrayerKind, String>{
  PrayerKind.fajr: 'gradient:14',
  PrayerKind.dhuhr: 'gradient:13',
  PrayerKind.asr: 'gradient:21',
  PrayerKind.maghrib: 'gradient:29',
  PrayerKind.isha: 'gradient:19',
};

/// Occasion-specific visual collections. These are selected ahead of ordinary
/// prayer scenes while the Hijri occasion is active; each slot remains stable
/// when the three-day schedule is rebuilt.
const occasionBackgroundIds = <WallpaperOccasionKind, List<String>>{
  WallpaperOccasionKind.islamicNewYear: [
    'gradient:63', 'gradient:49', 'gradient:56',
  ],
  WallpaperOccasionKind.ashura: [
    'gradient:11', 'gradient:58', 'gradient:59',
  ],
  WallpaperOccasionKind.shabEBarat: [
    'gradient:52', 'gradient:58', 'gradient:53',
  ],
  WallpaperOccasionKind.ramadan: [
    'gradient:41', 'gradient:61', 'gradient:62', 'gradient:53',
  ],
  WallpaperOccasionKind.lastTenNights: [
    'gradient:61', 'gradient:62', 'gradient:41', 'gradient:58',
  ],
  WallpaperOccasionKind.eidAlFitr: [
    'gradient:40', 'gradient:45', 'gradient:51', 'gradient:63',
  ],
  WallpaperOccasionKind.dayOfArafah: [
    'gradient:58', 'gradient:59', 'gradient:45',
  ],
  WallpaperOccasionKind.eidAlAdha: [
    'gradient:58', 'gradient:59', 'gradient:45', 'gradient:40',
  ],
};

/// One wallpaper to show. It starts at [start] and lasts until the next one.
class AutoGeneration {
  const AutoGeneration({
    required this.start,
    required this.content,
    required this.background,
  });

  final DateTime start;
  final ContentRef content;
  final String background;
}

class AutoPlan {
  const AutoPlan({
    required this.generations,
    required this.coversUntil,
    required this.rotation,
    this.note,
  });

  final List<AutoGeneration> generations;
  final DateTime coversUntil;
  final RotationInterval rotation;

  /// Something the person should know, for example a missing location.
  final String? note;
}

class _Slot {
  const _Slot(this.start, this.counter, this.prayer);

  final DateTime start;
  final int counter;
  final PrayerKind? prayer;
}

int _dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(2000)).inDays;

/// Islamic dates begin at sunset. When a location is available, a scheduled
/// wallpaper at or after Maghrib belongs to the following Hijri date. Without
/// a location, fall back to the same civil-midnight date used by the calendar.
HijriDate hijriDateAtWallpaperSlot(
  DateTime instant,
  PrayerSettings prayer, {
  required int offsetDays,
}) {
  var date = DateTime(instant.year, instant.month, instant.day);
  if (prayer.hasLocation) {
    for (final time in prayerTimesFor(prayer, date)) {
      if (time.kind == PrayerKind.maghrib && !instant.isBefore(time.time)) {
        date = DateTime(date.year, date.month, date.day + 1);
        break;
      }
    }
  }
  return hijriFromGregorian(date, offsetDays: offsetDays);
}

/// Returns the content pool appropriate for a scheduled wallpaper slot.
/// Manual updates use this too, so an occasion can never accidentally fall
/// back to the entire Quran/Hadith library.
List<ContentRef> contentPoolForWallpaperSlot({
  required DateTime slot,
  required PrayerSettings prayer,
  required int hijriOffset,
  required ContentKind kind,
  required List<ContentRef> ayahPool,
  required List<ContentRef> hadithPool,
}) {
  final occasion = wallpaperOccasionFor(
    hijriDateAtWallpaperSlot(slot, prayer, offsetDays: hijriOffset),
  );
  if (occasion == null) {
    return kind == ContentKind.ayah ? ayahPool : hadithPool;
  }
  return kind == ContentKind.ayah
      ? occasionAwareAyahPool(occasion, ayahPool)
      : occasionAwareHadithPool(occasion, hadithPool);
}

/// Builds the wallpapers for the next [days] days. Pure: no files, no clock.
/// The same slot always gets the same content and scene, so planning again
/// later never changes a wallpaper that is already planned.
///
/// Every local midnight also gets an entry that keeps the same content, so
/// the date and prayer times on the wallpaper are always the right day's.
AutoPlan planAutoGenerations({
  required DateTime now,
  required WallpaperSettings settings,
  required PrayerSettings prayer,
  required List<ContentRef> ayahPool,
  required List<ContentRef> hadithPool,
  required List<String> backgroundCandidates,
  bool prayerScenes = true,
  int days = 3,
}) {
  var rotation = settings.rotation;
  String? note;
  if (rotation == RotationInterval.byPrayer && !prayer.hasLocation) {
    rotation = RotationInterval.every12h;
    note =
        'No location is saved, so the wallpaper changes every 12 hours. '
        'Set your location in the Prayer tab.';
  }
  var end = DateTime(now.year, now.month, now.day + days);
  if (rotation == RotationInterval.manual && !settings.customIntervalEnabled) {
    return AutoPlan(
      generations: const [],
      coversUntil: end,
      rotation: rotation,
    );
  }

  final slots = <_Slot>[];
  if (settings.customIntervalEnabled) {
    // Keep a bounded rolling queue of prepared generations. The anchor is
    // saved when the user enables or changes the interval, so background
    // refreshes never restart a multi-day countdown or change a wallpaper early.
    final interval = settings.customIntervalMinutes.clamp(
      1,
      WallpaperSettings.maximumCustomIntervalMinutes,
    );
    final anchor = settings.customIntervalAnchorMillis == null
        ? DateTime(now.year, now.month, now.day, now.hour, now.minute)
        : DateTime.fromMillisecondsSinceEpoch(
            settings.customIntervalAnchorMillis!,
          );
    final elapsedMinutes = now.difference(anchor).inMinutes;
    final cycleIndex = elapsedMinutes < 0 ? 0 : elapsedMinutes ~/ interval;
    final first = anchor.add(Duration(minutes: interval * cycleIndex));
    // Always prepare one slot beyond the nominal planning horizon. This
    // gives the native wallpaper service the next exact transition time even
    // when the interval is longer than the three-day rolling horizon.
    final slotCount = min(
      WallpaperSettings.maximumCustomSlots,
      (((days * 24 * 60) / interval).ceil() + 1)
          .clamp(1, WallpaperSettings.maximumCustomSlots),
    ).toInt();
    end = first.add(Duration(minutes: interval * slotCount));
    for (var i = 0; i < slotCount; i++) {
      final start = first.add(Duration(minutes: interval * i));
      slots.add(_Slot(start, 2000000000 + cycleIndex + i, null));
    }
  }
  if (!settings.customIntervalEnabled) {
    switch (rotation) {
    case RotationInterval.byPrayer:
      for (var d = -1; d < days; d++) {
        final day = DateTime(now.year, now.month, now.day + d);
        final dn = _dayNumber(day);
        for (final t in prayerTimesFor(prayer, day)) {
          final i = autoPrayers.indexOf(t.kind);
          if (i < 0) {
            continue;
          }
          slots.add(_Slot(t.time, dn * 5 + i, t.kind));
        }
      }
    case RotationInterval.every12h:
      // Anchor to local midnight, not the time this plan was requested. This
      // preserves the slot sequence when the engine refreshes after noon.
      for (final s in slotStarts(
        DateTime(now.year, now.month, now.day),
        days * 2 + 1,
        rotation,
      )) {
        slots.add(_Slot(s, _dayNumber(s) * 2 + (s.hour >= 12 ? 1 : 0), null));
      }
    case RotationInterval.daily:
      for (final s in slotStarts(now, days, rotation)) {
        slots.add(_Slot(s, _dayNumber(s), null));
      }
    case RotationInterval.weekly:
      for (final s in slotStarts(now, 2, rotation)) {
        slots.add(_Slot(s, _dayNumber(s) ~/ 7, null));
      }
    case RotationInterval.manual:
      break;
    }
  }
  slots.sort((a, b) => a.start.compareTo(b.start));
  var first = 0;
  for (var i = 0; i < slots.length; i++) {
    if (!slots[i].start.isAfter(now)) {
      first = i;
    }
  }
  final scheduledSlots = slots.where((s) => s.start.isBefore(end)).toList();
  final activeStart = slots[first].start;
  final content = scheduledSlots
      .where((s) => !s.start.isBefore(activeStart))
      .toList();
  if (content.isEmpty) {
    return AutoPlan(
      generations: const [],
      coversUntil: end,
      rotation: rotation,
      note: note,
    );
  }

  // Choose exactly one source for every slot. On an occasion, alternate
  // Quran and Hadith using the slot's stable calendar counter. This keeps a
  // slot's choice identical when the planner is rerun later in the day.
  // Ordinary dates always retain the saved content preference. The Hijri
  // offset matches the wallpaper calendar's moon-sighting adjustment.
  final planByStart = <DateTime, PlanSlot>{};
  final recentContent = <String>[];
  // Plan earlier slots too, even though they are not returned. They seed the
  // same recent-content history when this schedule is rebuilt later.
  for (final slot in scheduledSlots) {
    final hijri = hijriDateAtWallpaperSlot(
      slot.start,
      prayer,
      offsetDays: settings.hijriOffset,
    );
    final occasion = wallpaperOccasionFor(hijri);
    final occasionAyahs = occasion == null
        ? ayahPool
        : occasionAwareAyahPool(occasion, ayahPool);
    final occasionHadiths = occasion == null
        ? hadithPool
        : occasionAwareHadithPool(occasion, hadithPool);
    final ContentMode mode;
    if (occasion == null) {
      mode = settings.contentMode;
    } else if (occasionAyahs.isNotEmpty && occasionHadiths.isNotEmpty) {
      // Stable parity means a Fajr slot keeps the same item if the schedule is
      // rebuilt after Dhuhr. One slot contains one source, never both.
      mode = slot.counter.isEven ? ContentMode.quran : ContentMode.hadith;
    } else if (occasionAyahs.isNotEmpty) {
      mode = ContentMode.quran;
    } else if (occasionHadiths.isNotEmpty) {
      mode = ContentMode.hadith;
    } else {
      mode = ContentMode.mixed;
    }
    final selected = buildPlan(
      from: slot.start,
      slots: 1,
      rotation: rotation,
      mode: mode,
      ayahPool: occasion == null ? ayahPool : occasionAyahs,
      hadithPool: occasion == null ? hadithPool : occasionHadiths,
      recentContent: recentContent,
      backgrounds: const [],
      backgroundMode: BackgroundMode.fixed,
      seed: 0,
      recentWindow: 200,
      startsOverride: [slot.start],
    );
    if (selected.isNotEmpty) {
      planByStart[slot.start] = selected.first;
      recentContent.insert(0, selected.first.content.key);
    }
  }
  // Earlier history slots may have had no eligible content (for example,
  // Hadith-only on the ordinary day before Ramadan when no Hadith library is
  // installed). Only the slots that are active now or still ahead must exist.
  if (content.any((slot) => !planByStart.containsKey(slot.start))) {
    return AutoPlan(
      generations: const [],
      coversUntil: end,
      rotation: rotation,
      note:
          note ??
          (settings.contentMode == ContentMode.quran
              ? 'No Quran text is available.'
              : 'No licensed hadith is installed yet, so there is nothing '
                    'to show for this content setting.'),
    );
  }

  final fixedId = backgroundIndexFor(settings.backgroundId) != null
      ? settings.backgroundId
      : 'gradient:0';
  final n = backgroundCandidates.length;

  final firstBackgroundCounter = content.isEmpty ? 0 : content.first.counter;
  String bgFor(_Slot s) {
    final hijri = hijriDateAtWallpaperSlot(
      s.start,
      prayer,
      offsetDays: settings.hijriOffset,
    );
    final occasion = wallpaperOccasionFor(hijri);
    if (occasion != null) {
      final themed = (occasionBackgroundIds[occasion.kind] ?? const <String>[])
          .where(backgroundCandidates.contains)
          .toList();
      if (themed.isNotEmpty) {
        return themed[s.counter.abs() % themed.length];
      }
    }
    if (rotation == RotationInterval.byPrayer &&
        prayerScenes &&
        s.prayer != null &&
        !backgroundCandidates.any((id) => id.startsWith('photo:'))) {
      final preferred = prayerSceneIds[s.prayer];
      if (preferred != null && backgroundCandidates.contains(preferred)) {
        return preferred;
      }
      return n == 0 ? fixedId : backgroundCandidates[(s.counter - firstBackgroundCounter) % n];
    }
    switch (settings.backgroundMode) {
      case BackgroundMode.fixed:
        return fixedId;
      case BackgroundMode.sequential:
        return n == 0 ? fixedId : backgroundCandidates[s.counter % n];
      case BackgroundMode.random:
        return n == 0
            ? fixedId
            : backgroundCandidates[Random(s.counter * 7919 + 13).nextInt(n)];
    }
  }

  final gens = <AutoGeneration>[
    for (final slot in content)
      AutoGeneration(
        start: slot.start,
        content: planByStart[slot.start]!.content,
        background: bgFor(slot),
      ),
  ];

  final contentCount = gens.length;
  for (var d = 0; d < days; d++) {
    final mid = DateTime(now.year, now.month, now.day + d);
    // Do not append a date-refresh generation beyond the bounded rolling
    // queue. It would make the plan contain work after coversUntil.
    if (!mid.isBefore(end)) {
      continue;
    }
    var idx = -1;
    for (var i = 0; i < contentCount; i++) {
      if (!gens[i].start.isAfter(mid)) {
        idx = i;
      }
    }
    if (idx < 0) {
      continue;
    }
    if (gens.any((g) => g.start == mid)) {
      continue;
    }
    gens.add(
      AutoGeneration(
        start: mid,
        content: gens[idx].content,
        background: gens[idx].background,
      ),
    );
  }
  gens.sort((a, b) => a.start.compareTo(b.start));

  return AutoPlan(
    generations: gens,
    coversUntil: end,
    rotation: rotation,
    note: note,
  );
}
