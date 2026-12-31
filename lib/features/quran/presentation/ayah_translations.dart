import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_reader_palette.dart';
import '../data/translation_providers.dart';
import '../data/translation_settings.dart';
import '../data/reader_settings.dart';

const urduFontFamily = 'NotoNastaliqUrdu';

/// Every installed translation of one ayah, each labelled with its translator.
/// [card] true: separate cards (ayah mode). False: plain lines that sit inside
/// the parchment (continuous mode). [whenEmpty] is shown when no pack is
/// installed or the packs cannot be read.
class AyahTranslations extends ConsumerWidget {
  const AyahTranslations({
    super.key,
    required this.surah,
    required this.ayah,
    required this.palette,
    this.card = false,
    this.whenEmpty,
  });

  final int surah;
  final int ayah;
  final NoorReaderPalette palette;
  final bool card;
  final Widget? whenEmpty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(tarjumaVisibleProvider)) return const SizedBox.shrink();
    final empty = whenEmpty ?? const SizedBox.shrink();
    final hidden = ref.watch(hiddenTranslationsProvider);
    final showEnglish = ref.watch(showEnglishProvider);
    final readerSettings = ref.watch(readerSettingsProvider);
    return ref
        .watch(translationPacksProvider)
        .when(
          loading: () => const SizedBox.shrink(),
          error: (e, s) => empty,
          data: (packs) {
            if (packs.isEmpty) return empty;
            final shown = orderedTranslations(
              packs.where(
                (p) =>
                    !hidden.contains(p.id) &&
                    (isUrduPack(p) || (showEnglish && isEnglishPack(p))),
              ),
            );
            if (shown.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final pack in shown)
                  _PackLine(
                    pack: pack,
                    surah: surah,
                    ayah: ayah,
                    palette: palette,
                    card: card,
                    urduFont: readerSettings.urduFont,
                    englishFont: readerSettings.englishFont,
                  ),
              ],
            );
          },
        );
  }
}

class _PackLine extends ConsumerWidget {
  const _PackLine({
    required this.pack,
    required this.surah,
    required this.ayah,
    required this.palette,
    required this.card,
    required this.urduFont,
    required this.englishFont,
  });

  final TranslationPack pack;
  final int surah;
  final int ayah;
  final NoorReaderPalette palette;
  final bool card;
  final UrduReaderFont urduFont;
  final EnglishReaderFont englishFont;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = ref
        .watch(translationSurahProvider((pack: pack.id, surah: surah)))
        .maybeWhen(data: (m) => m[ayah], orElse: () => null);
    if (text == null) return const SizedBox.shrink();

    // QuranEnc packs carry footnotes and ask for a visible credit line.
    final fromQuranEnc = pack.id.startsWith('quranenc.');
    final notes = !fromQuranEnc
        ? null
        : ref
              .watch(
                translationFootnotesProvider((pack: pack.id, surah: surah)),
              )
              .maybeWhen(data: (m) => m[ayah], orElse: () => null);
    final credit = !fromQuranEnc
        ? null
        : ref
              .watch(translationCreditProvider(pack.id))
              .maybeWhen(data: (v) => v, orElse: () => null);

    final p = palette;
    final dir = pack.isRtl ? TextDirection.rtl : TextDirection.ltr;
    final language = pack.language.toLowerCase();
    final urdu = language == 'ur' || language.startsWith('ur-');
    final fontFamily = urdu
        ? (urduFont == UrduReaderFont.nastaliq ? 'NotoNastaliqUrdu' : 'NotoNaskhArabic')
        : (isEnglishPack(pack) && englishFont == EnglishReaderFont.manrope ? 'Manrope' : null);
    final bodyColor = card ? p.text : p.parchmentText;
    final labelColor = card
        ? p.accentText
        : p.parchmentText.withValues(alpha: 0.7);

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          pack.translator,
          textDirection: dir,
          style: TextStyle(
            color: labelColor,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          text,
          textDirection: dir,
          style: TextStyle(
            color: bodyColor,
            fontFamily: fontFamily,
            fontSize: urdu ? 20 : 15,
            height: urdu ? 2.1 : 1.55,
          ),
        ),
        if (notes != null)
          _Footnotes(text: notes, dir: dir, color: labelColor, urdu: urdu, fontFamily: fontFamily),
        if (credit != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              credit,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: labelColor.withValues(alpha: 0.8),
                fontSize: 10.5,
              ),
            ),
          ),
      ],
    );

    if (!card) {
      return Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 4),
        child: body,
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
      child: body,
    );
  }
}

/// Collapsed by default. The footnotes are part of the translation and are
/// never dropped; this only folds them away until the reader asks for them.
class _Footnotes extends StatefulWidget {
  const _Footnotes({
    required this.text,
    required this.dir,
    required this.color,
    required this.urdu,
    required this.fontFamily,
  });

  final String text;
  final TextDirection dir;
  final Color color;
  final bool urdu;
  final String? fontFamily;

  @override
  State<_Footnotes> createState() => _FootnotesState();
}

class _FootnotesState extends State<_Footnotes> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Footnotes',
                    style: TextStyle(
                      color: widget.color,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Icon(
                    _open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                    color: widget.color,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_open)
          Text(
            widget.text,
            textDirection: widget.dir,
            style: TextStyle(
              color: widget.color,
              fontFamily: widget.fontFamily,
              fontSize: widget.urdu ? 17 : 13,
              height: widget.urdu ? 2.0 : 1.5,
            ),
          ),
      ],
    );
  }
}
