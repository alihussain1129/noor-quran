import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/prefs.dart';

/// Ids of translation packs the reader has chosen to hide.
class HiddenTranslationsNotifier extends Notifier<Set<String>> {
  static const _key = 'reader.hidden_translations';

  @override
  Set<String> build() =>
      (ref.read(sharedPrefsProvider).getStringList(_key) ?? const <String>[])
          .toSet();

  Future<void> setVisible(String packId, bool visible) async {
    final next = {...state};
    if (visible) {
      next.remove(packId);
    } else {
      next.add(packId);
    }
    state = next;
    await ref
        .read(sharedPrefsProvider)
        .setStringList(_key, next.toList()..sort());
  }
}

final hiddenTranslationsProvider =
    NotifierProvider<HiddenTranslationsNotifier, Set<String>>(
      HiddenTranslationsNotifier.new,
    );
