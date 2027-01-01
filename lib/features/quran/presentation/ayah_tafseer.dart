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
    final s = ref.watch(tafseerInlineProvider);
    if (!s.enabled) return const SizedBox.shrink();

    final packsState = ref.watch(tafseerBlocksPacksProvider);
    return packsState.when(
      loading: () => _status(context, loading: true),
      error: (_, _) => _status(
        context,
        onRetry: () => ref.invalidate(tafseerBlocksPacksProvider),
      ),
      data: (packs) {
        final pack = selectedInlinePack(packs, s.packId);
        if (pack == null) return const SizedBox.shrink();
        final blocksState = ref.watch(
          tafseerSurahBlocksProvider((pack: pack.id, surah: surah)),
        );
        return blocksState.when(
          loading: () => _status(context, loading: true),
          error: (_, _) => _status(
            context,
            onRetry: () => ref.invalidate(
              tafseerSurahBlocksProvider((pack: pack.id, surah: surah)),
            ),
          ),
          data: (byAyah) {
            final blocks = byAyah[ayah] ?? const <TafseerBlock>[];
            if (blocks.isEmpty) return const SizedBox.shrink();
            return _content(
              context,
              ref,
              pack,
              blocks,
            );
          },
        );
      },
    );
  }

  Widget _status(
    BuildContext context, {
    bool loading = false,
    VoidCallback? onRetry,
  }) {
    final l = AppLocalizations.of(context);
    final p = palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          if (loading)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator.adaptive(strokeWidth: 2),
            )
          else
            Icon(Icons.info_outline_rounded, size: 16, color: p.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              loading ? l.tafseerLoading : l.tafseerCouldNotRead,
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: Text(l.quranTryAgain),
            ),
        ],
      ),
    );
  }

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    TafseerBlocksPackInfo pack,
    List<TafseerBlock> blocks,
  ) {
    final urduFont = ref.watch(readerSettingsProvider).urduFont;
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
              AppLocalizations.of(context).tafseerCovers(
                b.ayahStart,
                b.ayahEnd,
              ),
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
      error: (_, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.tafseerCouldNotRead),
          TextButton(
            onPressed: () => ref.invalidate(tafseerBlocksPacksProvider),
            child: Text(l.quranTryAgain),
          ),
        ],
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
              title: Text(l.tafseerUnderEachAyah),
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
