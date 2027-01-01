import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_reader_palette.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../data/tafseer_blocks_providers.dart';
import '../data/tafseer_inline.dart';
import '../data/reader_settings.dart';
import '../data/translation_settings.dart'
    show isArabicLanguage, isUrduLanguage;
import 'quran_text_style.dart' show uthmaniFontFamily;

TafseerBlocksPackInfo? selectedInlinePack(
  List<TafseerBlocksPackInfo> packs,
  String? id,
) {
  if (packs.isEmpty) return null;
  for (final p in packs) {
    if (p.id == id) return p;
  }
  return packs.first;
}

/// Tafseer of one ayah from the chosen edition, shown under the tarjuma.
/// A block covering several ayat appears once, at its first ayah.
class AyahTafseer extends ConsumerWidget {
  const AyahTafseer({
    super.key,
    required this.surah,
    required this.ayah,
    required this.palette,
    this.card = true,
  });

  final int surah;
  final int ayah;
  final NoorReaderPalette palette;
  final bool card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final urduFont = ref.watch(readerSettingsProvider).urduFont;
    final s = ref.watch(tafseerInlineProvider);
    if (!s.enabled) return const SizedBox.shrink();
    final packs = ref
        .watch(tafseerBlocksPacksProvider)
        .maybeWhen(
          data: (v) => v,
          orElse: () => const <TafseerBlocksPackInfo>[],
        );
    final pack = selectedInlinePack(packs, s.packId);
    if (pack == null) return const SizedBox.shrink();
    final blocks = ref
        .watch(tafseerSurahBlocksProvider((pack: pack.id, surah: surah)))
        .maybeWhen(data: (m) => m[ayah], orElse: () => null);
    if (blocks == null || blocks.isEmpty) return const SizedBox.shrink();

    final l = AppLocalizations.of(context);
    final p = palette;
    final dir = pack.isRtl ? TextDirection.rtl : TextDirection.ltr;
    final urdu = isUrduLanguage(pack.language);
    final arabic = isArabicLanguage(pack.language);
    final fontFamily = urdu
        ? (urduFont == UrduReaderFont.nastaliq
            ? 'NotoNastaliqUrdu'
            : 'NotoNaskhArabic')
        : (arabic ? uthmaniFontFamily : null);
    final largeScript = urdu || arabic;
    final body = card ? p.text : p.parchmentText;
    final label = card ? p.accentText : p.parchmentText.withValues(alpha: 0.7);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          pack.title,
          style: TextStyle(
            color: label,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        for (final b in blocks) ...[
          const SizedBox(height: 6),
          Text(
            b.type,
            textDirection: dir,
            style: TextStyle(
              color: label,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (b.ayahEnd > b.ayahStart)
            Text(
              l.tafseerCovers(b.ayahStart, b.ayahEnd),
              style: TextStyle(color: label, fontSize: 11),
            ),
          const SizedBox(height: 2),
          Text(
            b.text,
            textDirection: dir,
            style: TextStyle(
              color: body,
              fontFamily: fontFamily,
              fontSize: largeScript ? 19 : 15,
              height: largeScript ? 2.0 : 1.55,
            ),
          ),
        ],
      ],
    );

    if (!card) {
      return Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 4),
        child: content,
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(NoorSpacing.md),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
      ),
      child: content,
    );
  }
}

/// Settings: show tafseer under each ayah, and from which edition.
class TafseerToggles extends ConsumerWidget {
  const TafseerToggles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return ref.watch(tafseerBlocksPacksProvider).when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
      error: (_, _) => Text(
        l.tafseerCouldNotRead,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      data: (packs) {
        if (packs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              l.readerNoTafseerPacks,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          );
        }
        final s = ref.watch(tafseerInlineProvider);
        final n = ref.read(tafseerInlineProvider.notifier);
        final sel = selectedInlinePack(packs, s.packId)!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tafseer under each ayah'),
              subtitle: Text('${sel.title} · ${sel.author}'),
              value: s.enabled,
              onChanged: (v) => n.setEnabled(v),
            ),
            if (s.enabled && packs.length > 1)
              Wrap(
                spacing: 8,
                children: [
                  for (final p in packs)
                    ChoiceChip(
                      label: Text(p.title),
                      selected: p.id == sel.id,
                      onSelected: (_) => n.setPack(p.id),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}
