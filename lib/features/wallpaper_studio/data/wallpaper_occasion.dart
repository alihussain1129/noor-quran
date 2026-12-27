import 'hijri.dart';
import 'wallpaper_planner.dart';

/// Islamic calendar occasions that can temporarily influence auto wallpapers.
/// The date is calculated with the same user-adjustable Hijri offset as Noor's
/// wallpaper calendar.
enum WallpaperOccasionKind {
  islamicNewYear,
  ashura,
  shabEBarat,
  ramadan,
  lastTenNights,
  eidAlFitr,
  dayOfArafah,
  eidAlAdha,
}

class WallpaperOccasion {
  const WallpaperOccasion({
    required this.kind,
    required this.title,
    this.isDisputedObservance = false,
    this.editorialNote,
  });

  final WallpaperOccasionKind kind;
  final String title;

  /// True means the date is observed by some communities but is not a
  /// universally agreed special night or religious observance.
  final bool isDisputedObservance;

  /// UI/content guidance; this is not itself a religious ruling.
  final String? editorialNote;
}

/// Returns the occasion for a Hijri date, or null for an ordinary date.
/// Ramadan's final ten nights receive their own more specific profile.
WallpaperOccasion? wallpaperOccasionFor(HijriDate date) {
  if (date.month == 9 && date.day >= 21 && date.day <= 30) {
    return const WallpaperOccasion(
      kind: WallpaperOccasionKind.lastTenNights,
      title: 'Last ten nights of Ramadan',
      editorialNote:
          'Do not assert a fixed Laylatul Qadr date; the exact night is not known.',
    );
  }
  if (date.month == 9) {
    return const WallpaperOccasion(
      kind: WallpaperOccasionKind.ramadan,
      title: 'Ramadan',
    );
  }
  if (date.month == 10 && date.day == 1) {
    return const WallpaperOccasion(
      kind: WallpaperOccasionKind.eidAlFitr,
      title: 'Eid al-Fitr',
    );
  }
  if (date.month == 12 && date.day == 9) {
    return const WallpaperOccasion(
      kind: WallpaperOccasionKind.dayOfArafah,
      title: 'Day of Arafah',
    );
  }
  if (date.month == 12 && date.day == 10) {
    return const WallpaperOccasion(
      kind: WallpaperOccasionKind.eidAlAdha,
      title: 'Eid al-Adha',
    );
  }
  if (date.month == 1 && date.day == 10) {
    return const WallpaperOccasion(
      kind: WallpaperOccasionKind.ashura,
      title: 'Ashura',
    );
  }
  if (date.month == 1 && date.day == 1) {
    return const WallpaperOccasion(
      kind: WallpaperOccasionKind.islamicNewYear,
      title: 'Islamic New Year',
    );
  }
  if (date.month == 8 && date.day == 15) {
    return const WallpaperOccasion(
      kind: WallpaperOccasionKind.shabEBarat,
      title: "15 Sha'ban",
      isDisputedObservance: true,
      editorialNote:
          'Community observance; do not present disputed narrations or '
          'specific rituals as universally established Sunnah.',
    );
  }
  return null;
}


/// Curated Quran references for occasions with a direct textual connection.
/// A null result means no special verse set has been assigned; it does not
/// imply that the occasion itself is prescribed by the Quran.
Set<String>? occasionAyahReferences(WallpaperOccasion occasion) {
  switch (occasion.kind) {
    case WallpaperOccasionKind.ramadan:
      return const {'2:183', '2:185'};
    case WallpaperOccasionKind.lastTenNights:
      return const {'2:185', '97:1', '97:2', '97:3', '97:4', '97:5'};
    case WallpaperOccasionKind.eidAlFitr:
      return const {'2:185'};
    case WallpaperOccasionKind.dayOfArafah:
      return const {'2:198'};
    case WallpaperOccasionKind.eidAlAdha:
      return const {'22:34', '22:35', '22:36', '22:37'};
    case WallpaperOccasionKind.islamicNewYear:
    case WallpaperOccasionKind.ashura:
    case WallpaperOccasionKind.shabEBarat:
      return null;
  }
}

/// Restricts the Quran pool when Noor has an explicitly curated reference set.
/// If no set is defined, the general verified Quran pool remains available.
List<ContentRef> occasionAwareAyahPool(
  WallpaperOccasion occasion,
  List<ContentRef> pool,
) {
  final refs = occasionAyahReferences(occasion);
  if (refs == null) return pool;
  final allowed = refs;
  return pool.where((item) => allowed.contains(item.id)).toList();
}
