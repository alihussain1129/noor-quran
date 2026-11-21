import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/prefs.dart';

/// Favourite surah numbers, persisted locally.
class FavouriteSurahsNotifier extends Notifier<Set<int>> {
  static const _key = 'quran.favourite_surahs';

  @override
  Set<int> build() {
    final raw =
        ref.read(sharedPrefsProvider).getStringList(_key) ?? const <String>[];
    return raw
        .map(int.tryParse)
        .whereType<int>()
        .where((n) => n >= 1 && n <= 114)
        .toSet();
  }

  Future<void> toggle(int surah) async {
    if (surah < 1 || surah > 114) return;
    final next = {...state};
    if (!next.remove(surah)) next.add(surah);
    state = next;
    final sorted = next.toList()..sort();
    await ref
        .read(sharedPrefsProvider)
        .setStringList(_key, sorted.map((e) => '$e').toList());
  }
}

final favouriteSurahsProvider =
    NotifierProvider<FavouriteSurahsNotifier, Set<int>>(
      FavouriteSurahsNotifier.new,
    );
