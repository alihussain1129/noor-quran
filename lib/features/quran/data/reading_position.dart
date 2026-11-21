import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/prefs.dart';

class ReadingPosition {
  const ReadingPosition(this.surah, this.ayah);
  final int surah;
  final int ayah;

  @override
  bool operator ==(Object other) =>
      other is ReadingPosition && other.surah == surah && other.ayah == ayah;

  @override
  int get hashCode => Object.hash(surah, ayah);

  @override
  String toString() => 'ReadingPosition($surah:$ayah)';
}

bool _validSurah(int s) => s >= 1 && s <= 114;

/// The last place the reader was. Identity is surah + ayah, never a page or
/// scroll offset, so it survives font-size and mode changes.
class LastReadNotifier extends Notifier<ReadingPosition?> {
  static const _kSurah = 'lastread.surah';
  static const _kAyah = 'lastread.ayah';

  @override
  ReadingPosition? build() {
    final p = ref.read(sharedPrefsProvider);
    final s = p.getInt(_kSurah);
    final a = p.getInt(_kAyah);
    if (s == null || a == null || !_validSurah(s) || a < 1) return null;
    return ReadingPosition(s, a);
  }

  Future<void> save(int surah, int ayah) async {
    if (!_validSurah(surah) || ayah < 1) return;
    state = ReadingPosition(surah, ayah);
    final p = ref.read(sharedPrefsProvider);
    await p.setInt(_kSurah, surah);
    await p.setInt(_kAyah, ayah);
  }
}

final lastReadProvider = NotifierProvider<LastReadNotifier, ReadingPosition?>(
  LastReadNotifier.new,
);
