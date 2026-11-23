import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/prefs.dart';
import 'surah_meta_data.dart';

class TafseerPosition {
  const TafseerPosition(this.packId, this.surah, this.ayah);
  final String packId;
  final int surah;
  final int ayah;

  @override
  bool operator ==(Object other) =>
      other is TafseerPosition &&
      other.packId == packId &&
      other.surah == surah &&
      other.ayah == ayah;

  @override
  int get hashCode => Object.hash(packId, surah, ayah);

  @override
  String toString() => 'TafseerPosition($packId $surah:$ayah)';
}

bool _valid(String pack, int surah, int ayah) =>
    pack.isNotEmpty &&
    surah >= 1 &&
    surah <= surahMetaData.length &&
    ayah >= 1 &&
    ayah <= surahMetaData[surah - 1].ayahs;

/// The last tafseer place the reader was. Identity is pack + surah + ayah.
/// Anything that is not a real ayah is ignored, never saved.
class TafseerLastReadNotifier extends Notifier<TafseerPosition?> {
  static const _kPack = 'tafseer.lastread.pack';
  static const _kSurah = 'tafseer.lastread.surah';
  static const _kAyah = 'tafseer.lastread.ayah';

  @override
  TafseerPosition? build() {
    final p = ref.read(sharedPrefsProvider);
    try {
      final pack = p.getString(_kPack);
      final s = p.getInt(_kSurah);
      final a = p.getInt(_kAyah);
      if (pack == null || s == null || a == null || !_valid(pack, s, a)) {
        return null;
      }
      return TafseerPosition(pack, s, a);
    } catch (_) {
      return null; // a stored value of the wrong type is ignored
    }
  }

  Future<void> save(String packId, int surah, int ayah) async {
    if (!_valid(packId, surah, ayah)) return;
    final next = TafseerPosition(packId, surah, ayah);
    if (state == next) return;
    state = next;
    final p = ref.read(sharedPrefsProvider);
    try {
      await p.setString(_kPack, packId);
      await p.setInt(_kSurah, surah);
      await p.setInt(_kAyah, ayah);
    } catch (_) {
      // Best effort: the in-memory position still works this session.
    }
  }
}

final tafseerLastReadProvider =
    NotifierProvider<TafseerLastReadNotifier, TafseerPosition?>(
      TafseerLastReadNotifier.new,
    );
