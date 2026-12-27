import 'hijri.dart';
import 'wallpaper_planner.dart';

/// Bump when occasion content mappings or selection rules change. This is
/// included in the auto-schedule fingerprint so old planned content refreshes.
const wallpaperOccasionPolicyVersion = 2;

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
      editorialNote:
          'This is a Quran passage about Musa and the rescue of Bani Israel; '
          'it does not identify the date of Ashura.',
    );
  }
  if (date.month == 1 && date.day == 1) {
    return const WallpaperOccasion(
      kind: WallpaperOccasionKind.islamicNewYear,
      title: 'Islamic New Year',
      editorialNote:
          'The verse is a general reminder to reflect on deeds, not a '
          'prescribed New Year observance.',
    );
  }
  if (date.month == 8 && date.day == 15) {
    return const WallpaperOccasion(
      kind: WallpaperOccasionKind.shabEBarat,
      title: "15 Sha'ban",
      isDisputedObservance: true,
      editorialNote:
          'Community observance with differing scholarly views. The verse '
          'is a general reminder about Allah’s mercy, not proof of a '
          'special prescribed observance or ritual.',
    );
  }
  return null;
}


/// Curated Quran references selected for an occasion. Some are direct
/// contextual passages; editorial notes distinguish general reminders from
/// texts that actually mention the event.
Set<String> occasionAyahReferences(WallpaperOccasion occasion) {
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
      return const {'59:18'};
    case WallpaperOccasionKind.ashura:
      return const {'10:90'};
    case WallpaperOccasionKind.shabEBarat:
      return const {'39:53'};
  }
}

/// Restricts the Quran pool when Noor has an explicitly curated reference set.
/// If no set is defined, the general verified Quran pool remains available.
List<ContentRef> occasionAwareAyahPool(
  WallpaperOccasion occasion,
  List<ContentRef> pool,
) {
  final allowed = occasionAyahReferences(occasion);
  return pool.where((item) => allowed.contains(item.id)).toList();
}


/// Hadith IDs are source-issued Sahih al-Bukhari numbers. Only records with
/// an explicit connection to the occasion are selected; unsupported dates
/// use their curated Quran reminder rather than an unrelated Hadith.
Set<String> occasionHadithReferences(WallpaperOccasion occasion) {
  switch (occasion.kind) {
    case WallpaperOccasionKind.ramadan:
      return const {'1901', '1902'};
    case WallpaperOccasionKind.lastTenNights:
      return const {'2017', '2018'};
    case WallpaperOccasionKind.eidAlFitr:
      return const {'952', '953'};
    case WallpaperOccasionKind.eidAlAdha:
      return const {'968'};
    case WallpaperOccasionKind.ashura:
      return const {'2002', '2004'};
    case WallpaperOccasionKind.islamicNewYear:
    case WallpaperOccasionKind.shabEBarat:
    case WallpaperOccasionKind.dayOfArafah:
      return const {};
  }
}

/// Returns only source-issued Hadith IDs curated for this occasion.
List<ContentRef> occasionAwareHadithPool(
  WallpaperOccasion occasion,
  List<ContentRef> pool,
) {
  final allowed = occasionHadithReferences(occasion);
  return pool.where((item) => allowed.contains(item.id)).toList();
}
