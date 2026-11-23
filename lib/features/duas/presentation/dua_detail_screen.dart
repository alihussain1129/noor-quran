import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../data/duas_providers.dart';

const _rtlLanguages = {'ar', 'dv', 'fa', 'he', 'ps', 'sd', 'ug', 'ur'};
const _languageNames = {'en': 'English', 'ur': 'Urdu', 'ar': 'Arabic'};

List<String> _orderedLanguages(Iterable<String> keys) {
  final present = keys.toSet();
  final first = [
    for (final k in const ['ur', 'en', 'ar'])
      if (present.contains(k)) k,
  ];
  final rest = present.where((k) => !first.contains(k)).toList()..sort();
  return [...first, ...rest];
}

/// One dua: Arabic, transliteration, translations and reference, all exactly
/// as installed, with the source and attribution always shown.
class DuaDetailScreen extends ConsumerWidget {
  const DuaDetailScreen({super.key, required this.entry});

  final DuaEntry entry;

  String _copyText() {
    final parts = <String>[entry.arabic];
    final t = entry.transliteration;
    if (t != null) parts.add(t);
    for (final k in _orderedLanguages(entry.translations.keys)) {
      parts.add(entry.translations[k]!);
    }
    final r = entry.reference;
    if (r != null) parts.add(r);
    return parts.join('\n\n');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final packs = ref
        .watch(duaPacksProvider)
        .maybeWhen(data: (v) => v, orElse: () => const <DuaPack>[]);
    DuaPack? pack;
    for (final p in packs) {
      if (p.id == entry.packId) pack = p;
    }
    final title = entry.title;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          title ?? entry.category,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
        ),
        actions: [
          IconButton(
            tooltip: 'Copy dua',
            icon: const Icon(Icons.copy_rounded),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await Clipboard.setData(ClipboardData(text: _copyText()));
              messenger.showSnackBar(const SnackBar(content: Text('Copied')));
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(NoorSpacing.md),
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  entry.arabic,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontFamily: 'NotoNaskhArabic',
                    fontSize: 28,
                    height: 1.9,
                  ),
                ),
              ),
            ),
          ),
          if (entry.transliteration != null) ...[
            const SizedBox(height: NoorSpacing.md),
            Text(
              entry.transliteration!,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontStyle: FontStyle.italic,
                color: cs.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
          for (final lang in _orderedLanguages(entry.translations.keys)) ...[
            const SizedBox(height: NoorSpacing.md),
            Text(
              _languageNames[lang] ?? lang.toUpperCase(),
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: NoorSpacing.xs),
            SizedBox(
              width: double.infinity,
              child: Text(
                entry.translations[lang]!,
                textDirection: _rtlLanguages.contains(lang)
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                style: TextStyle(
                  fontFamily: lang == 'ur'
                      ? 'NotoNastaliqUrdu'
                      : (lang == 'ar' ? 'NotoNaskhArabic' : null),
                  fontSize: 18,
                  height: lang == 'ur' ? 2.0 : 1.5,
                ),
              ),
            ),
          ],
          if (entry.reference != null) ...[
            const SizedBox(height: NoorSpacing.md),
            Text(
              'Reference: ${entry.reference}',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ],
          if (pack != null) ...[
            const SizedBox(height: NoorSpacing.lg),
            Text(
              'Source: ${pack.sourceName}'
              '${pack.edition == null ? '' : ' · ${pack.edition}'}',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            if (pack.attribution != null)
              Padding(
                padding: const EdgeInsets.only(top: NoorSpacing.xs),
                child: Text(
                  pack.attribution!,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
