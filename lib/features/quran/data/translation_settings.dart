import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/prefs.dart';
import 'translation_repository.dart';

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

/// Whether English translations are included in the reader. Off by default.
/// Stored in the same preferences as the other reader settings, so the
/// existing backup and restore carry it.
class ShowEnglishNotifier extends Notifier<bool> {
  static const key = 'reader.show_english';

  @override
  bool build() => ref.read(sharedPrefsProvider).getBool(key) ?? false;

  Future<void> set(bool value) async {
    state = value;
    await ref.read(sharedPrefsProvider).setBool(key, value);
  }
}

final showEnglishProvider = NotifierProvider<ShowEnglishNotifier, bool>(
  ShowEnglishNotifier.new,
);

bool isUrduLanguage(String language) {
  final lang = language.trim().toLowerCase().replaceAll('_', '-');
  return lang == 'ur' || lang == 'urdu' || lang.startsWith('ur-');
}

bool isUrduPack(TranslationPack p) => isUrduLanguage(p.language);

bool isArabicLanguage(String language) {
  final lang = language.trim().toLowerCase().replaceAll('_', '-');
  return lang == 'ar' || lang.startsWith('ar-');
}

bool isEnglishPack(TranslationPack p) {
  final lang = p.language.trim().toLowerCase().replaceAll('_', '-');
  final id = p.id.trim().toLowerCase();
  return lang == 'en' ||
      lang == 'eng' ||
      lang.startsWith('en-') ||
      lang == 'english' ||
      id.startsWith('en.') ||
      id.contains('english');
}

/// Urdu first, other languages next, English last. Order inside a group is
/// the order the packs came in.
List<TranslationPack> orderedTranslations(Iterable<TranslationPack> packs) {
  int rank(TranslationPack p) =>
      isUrduPack(p) ? 0 : (isEnglishPack(p) ? 2 : 1);
  final list = packs.toList();
  final index = {for (var i = 0; i < list.length; i++) list[i].id: i};
  list.sort((a, b) {
    final c = rank(a).compareTo(rank(b));
    return c != 0 ? c : index[a.id]!.compareTo(index[b.id]!);
  });
  return list;
}

/// Master Tarjuma switch for the reader. On by default. Turning it off only
/// hides the inline translations; packs, databases and the per-pack and
/// English preferences are left untouched.
class TarjumaVisibleNotifier extends Notifier<bool> {
  static const key = 'reader.tarjuma_visible';

  @override
  bool build() => ref.read(sharedPrefsProvider).getBool(key) ?? true;

  Future<void> set(bool value) async {
    state = value;
    await ref.read(sharedPrefsProvider).setBool(key, value);
  }
}

final tarjumaVisibleProvider = NotifierProvider<TarjumaVisibleNotifier, bool>(
  TarjumaVisibleNotifier.new,
);
