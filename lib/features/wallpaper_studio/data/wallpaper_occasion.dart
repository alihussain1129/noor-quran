import 'hijri.dart';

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
