import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/prefs.dart';
import 'surah_meta_data.dart';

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

class ReadingHistoryEntry {
  const ReadingHistoryEntry({
    required this.surah,
    required this.ayah,
    required this.visitedAt,
  });

  final int surah;
  final int ayah;
  final int visitedAt;

  Map<String, int> toJson() => {
    'surah': surah,
    'ayah': ayah,
    'visitedAt': visitedAt,
  };
}

bool _validSurah(int s) => s >= 1 && s <= 114;
bool _validAyah(int surah, int ayah) =>
    _validSurah(surah) && ayah >= 1 && ayah <= surahMetaData[surah - 1].ayahs;

class ReadingHistoryNotifier extends Notifier<List<ReadingHistoryEntry>> {
  static const _key = 'quran.reading_history';
  static const _maximumEntries = 30;

  @override
  List<ReadingHistoryEntry> build() {
    final raw = ref.read(sharedPrefsProvider).getString(_key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((item) {
            final surah = (item['surah'] as num?)?.toInt() ?? 0;
            final ayah = (item['ayah'] as num?)?.toInt() ?? 0;
            final visitedAt = (item['visitedAt'] as num?)?.toInt() ?? 0;
            return ReadingHistoryEntry(
              surah: surah,
              ayah: ayah,
              visitedAt: visitedAt,
            );
          })
          .where((item) => _validAyah(item.surah, item.ayah) && item.visitedAt > 0)
          .take(_maximumEntries)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> record(int surah, int ayah) async {
    if (!_validAyah(surah, ayah)) return;
    final entry = ReadingHistoryEntry(
      surah: surah,
      ayah: ayah,
      visitedAt: DateTime.now().millisecondsSinceEpoch,
    );
    state = [
      entry,
      ...state.where((item) => item.surah != surah || item.ayah != ayah),
    ].take(_maximumEntries).toList(growable: false);
    await ref.read(sharedPrefsProvider).setString(
      _key,
      jsonEncode(state.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> clear() async {
    state = const [];
    await ref.read(sharedPrefsProvider).remove(_key);
  }
}

final readingHistoryProvider =
    NotifierProvider<ReadingHistoryNotifier, List<ReadingHistoryEntry>>(
      ReadingHistoryNotifier.new,
    );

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
    if (s == null || a == null || !_validAyah(s, a)) return null;
    return ReadingPosition(s, a);
  }

  Future<void> save(int surah, int ayah) async {
    if (!_validAyah(surah, ayah)) return;
    state = ReadingPosition(surah, ayah);
    final p = ref.read(sharedPrefsProvider);
    await p.setInt(_kSurah, surah);
    await p.setInt(_kAyah, ayah);
    final history = ref.read(readingHistoryProvider);
    final alreadyMostRecent = history.isNotEmpty &&
        history.first.surah == surah &&
        history.first.ayah == ayah;
    if (!alreadyMostRecent) {
      await ref.read(readingHistoryProvider.notifier).record(surah, ayah);
    }
  }
}

final lastReadProvider = NotifierProvider<LastReadNotifier, ReadingPosition?>(
  LastReadNotifier.new,
);
