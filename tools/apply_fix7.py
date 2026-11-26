#!/usr/bin/env python3
"""fix7: optional English translation (off by default), Urdu always above it.

Reuses the existing translation settings (one new bool: reader.show_english).
All-or-nothing: every anchor must match, otherwise nothing is written.
Each changed file is backed up first (<name>.<stamp>.bak)."""
import re, shutil, time
from pathlib import Path

SET = Path("lib/features/quran/data/translation_settings.dart")
AT = Path("lib/features/quran/presentation/ayah_translations.dart")
TT = Path("lib/features/quran/presentation/translation_toggles.dart")
TEST = Path("test/features/surah_screen_test.dart")


def once(text, old, new, label):
    n = text.count(old)
    if n != 1:
        raise SystemExit(f"STOP ({label}): anchor found {n} times, expected 1. Nothing changed.")
    return text.replace(old, new)


settings = SET.read_text(encoding="utf-8")
at = AT.read_text(encoding="utf-8")
tt = TT.read_text(encoding="utf-8")
test = TEST.read_text(encoding="utf-8")

if "showEnglishProvider" in settings:
    raise SystemExit("STOP: fix7 looks already applied. Nothing changed.")
if "class TranslationToggles" not in tt:
    raise SystemExit("STOP: translation_toggles.dart is not the expected file. Nothing changed.")

# 1. settings: one new preference + two small helpers
settings = once(settings,
    "import '../../../core/storage/prefs.dart';\n",
    "import '../../../core/storage/prefs.dart';\nimport 'translation_repository.dart';\n",
    "settings import")
settings = settings.rstrip("\n") + """

/// Whether English translations are shown under the Urdu. Off by default.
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

bool isEnglishPack(TranslationPack p) {
  final lang = p.language.toLowerCase();
  final id = p.id.toLowerCase();
  return lang == 'en' ||
      lang.startsWith('en-') ||
      lang == 'english' ||
      id.startsWith('en.') ||
      id.contains('english');
}

/// Urdu first, other languages next, English last. Order inside a group is
/// the order the packs came in.
List<TranslationPack> orderedTranslations(Iterable<TranslationPack> packs) {
  int rank(TranslationPack p) =>
      p.language == 'ur' ? 0 : (isEnglishPack(p) ? 2 : 1);
  final list = packs.toList();
  final index = {for (var i = 0; i < list.length; i++) list[i].id: i};
  list.sort((a, b) {
    final c = rank(a).compareTo(rank(b));
    return c != 0 ? c : index[a.id]!.compareTo(index[b.id]!);
  });
  return list;
}
"""

# 2. per-ayah display: hide English unless switched on, Urdu above English
at = once(at,
    "    final hidden = ref.watch(hiddenTranslationsProvider);\n",
    "    final hidden = ref.watch(hiddenTranslationsProvider);\n"
    "    final showEnglish = ref.watch(showEnglishProvider);\n",
    "ayah watch")
at = once(at,
    "            final shown = packs.where((p) => !hidden.contains(p.id)).toList();\n",
    "            final shown = orderedTranslations(\n"
    "              packs.where(\n"
    "                (p) =>\n"
    "                    !hidden.contains(p.id) &&\n"
    "                    (showEnglish || !isEnglishPack(p)),\n"
    "              ),\n"
    "            );\n",
    "ayah shown")

# 3. settings sheet: a clear English switch above the per-translation switches
tt = """import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../data/translation_providers.dart';
import '../data/translation_settings.dart';

/// Arabic and Urdu always show. English is a separate switch, off by default.
/// Hidden packs stay installed.
class TranslationToggles extends ConsumerWidget {
  const TranslationToggles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packs = ref
        .watch(translationPacksProvider)
        .maybeWhen(data: (v) => v, orElse: () => const <TranslationPack>[]);
    if (packs.isEmpty) return const SizedBox.shrink();
    final hidden = ref.watch(hiddenTranslationsProvider);
    final notifier = ref.read(hiddenTranslationsProvider.notifier);
    final showEnglish = ref.watch(showEnglishProvider);
    final hasEnglish = packs.any(isEnglishPack);
    final listed = orderedTranslations(
      packs.where((p) => showEnglish || !isEnglishPack(p)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        if (hasEnglish)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('English translation'),
            subtitle: const Text('Shown below the Urdu. Off by default.'),
            value: showEnglish,
            onChanged: (v) =>
                unawaited(ref.read(showEnglishProvider.notifier).set(v)),
          ),
        Text(AppLocalizations.of(context).readerTranslations),
        for (final pack in listed)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(pack.translator),
            subtitle: Text(pack.title),
            value: !hidden.contains(pack.id),
            onChanged: (v) => unawaited(notifier.setVisible(pack.id, v)),
          ),
      ],
    );
  }
}
"""

# 4. existing tests: they expect English by default, so they now ask for it
test = once(test,
    "  SharedPreferences.setMockInitialValues({if (ayahMode) 'reader.mode': 1});\n",
    "  SharedPreferences.setMockInitialValues({\n"
    "    if (ayahMode) 'reader.mode': 1,\n"
    "    if (english) 'reader.show_english': true,\n"
    "  });\n",
    "test prefs")
test = once(test,
    "  List<TafseerPack> tafseer = const [],\n}) async {",
    "  List<TafseerPack> tafseer = const [],\n  bool english = false,\n}) async {",
    "test param")
test, n = re.subn(r"(packs: const \[[^\]]*_en[^\]]*\])", r"\1, english: true", test)
if n < 5:
    raise SystemExit(f"STOP: expected at least 5 English test calls, found {n}. Nothing changed.")

stamp = time.strftime("%Y%m%d-%H%M%S")
for f, t in ((SET, settings), (AT, at), (TT, tt), (TEST, test)):
    shutil.copy2(f, f.with_name(f"{f.name}.{stamp}.bak"))
    f.write_text(t, encoding="utf-8")
print(f"fix7 applied ({n} existing test calls updated); backups end in {stamp}.bak")
