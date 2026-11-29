import '../../quran/data/tafseer_blocks_repository.dart';

/// How Tafseer relates to one displayed Ayah.
enum TafseerPlacement {
  /// No Tafseer text exists for this Ayah.
  none,

  /// A block starts at this Ayah. Show its full text.
  own,

  /// An earlier block covers this Ayah. Show only a coverage reference.
  coveredByEarlier,
}

class WallpaperTafseer {
  const WallpaperTafseer._(
    this.placement, {
    this.text,
    this.rangeStart,
    this.rangeEnd,
  });

  const WallpaperTafseer.none() : this._(TafseerPlacement.none);

  final TafseerPlacement placement;
  final String? text;
  final int? rangeStart;
  final int? rangeEnd;

  bool get hasText => placement == TafseerPlacement.own && text != null;
  bool get isReferenceOnly => placement == TafseerPlacement.coveredByEarlier;
}

/// Picks the Tafseer for [ayah] from blocks grouped by start Ayah.
/// Surah-level blocks (start 0) are ignored. Text is never changed.
WallpaperTafseer resolveWallpaperTafseer({
  required Map<int, List<TafseerBlock>> byStart,
  required int ayah,
}) {
  final own = (byStart[ayah] ?? const <TafseerBlock>[])
      .where((b) => b.ayahStart > 0 && b.text.trim().isNotEmpty)
      .toList();
  if (own.isNotEmpty) {
    var end = ayah;
    for (final b in own) {
      if (b.ayahEnd > end) end = b.ayahEnd;
    }
    return WallpaperTafseer._(
      TafseerPlacement.own,
      text: own.map((b) => b.text.trim()).join('\n\n'),
      rangeStart: ayah,
      rangeEnd: end,
    );
  }
  for (final entry in byStart.entries) {
    if (entry.key <= 0 || entry.key >= ayah) continue;
    for (final b in entry.value) {
      if (b.ayahEnd >= ayah && b.text.trim().isNotEmpty) {
        return WallpaperTafseer._(
          TafseerPlacement.coveredByEarlier,
          rangeStart: b.ayahStart,
          rangeEnd: b.ayahEnd,
        );
      }
    }
  }
  return const WallpaperTafseer.none();
}
