import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_reader_palette.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/noor_panel.dart';
import '../data/tafseer_blocks_providers.dart';
import '../data/reader_settings.dart';
import '../data/translation_settings.dart'
    show isArabicLanguage, isUrduLanguage;
import 'quran_text_style.dart' show uthmaniFontFamily;

/// Typed tafseer for one ayah: every block whose range contains the ayah, in
/// the source's own order (the passage first, then the ayah commentary and its
/// continuation), with the sura-level notes in a separate section. Text is
/// shown exactly as stored; the type label is the source's own.
class TafseerBlocksBody extends ConsumerWidget {
  const TafseerBlocksBody({
    super.key,
    required this.pack,
    required this.surah,
    required this.ayah,
    required this.palette,
  });

  final TafseerBlocksPackInfo pack;
  final int surah;
  final int ayah;
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final urduFont = ref.watch(readerSettingsProvider).urduFont;
    final p = palette;
    final dir = pack.isRtl ? TextDirection.rtl : TextDirection.ltr;
    final urdu = isUrduLanguage(pack.language);
    final arabic = isArabicLanguage(pack.language);
    final family = urdu
        ? (urduFont == UrduReaderFont.nastaliq
            ? 'NotoNastaliqUrdu'
            : 'NotoNaskhArabic')
        : (arabic ? uthmaniFontFamily : null);
    final big = urdu || arabic;
    final bodyStyle = TextStyle(
      color: p.text,
      fontFamily: family,
      fontSize: big ? 19 : 15,
      height: big ? 2.0 : 1.55,
    );
    final info = [
      pack.title,
      ?pack.publisher,
      if (pack.version != null) 'v${pack.version}',
    ].join(' · ');

    final ayahBlocks = ref.watch(
      tafseerBlocksForAyahProvider((pack: pack.id, surah: surah, ayah: ayah)),
    );
    final suraBlocks = ref.watch(
      tafseerBlocksForSurahProvider((pack: pack.id, surah: surah)),
    );

    Widget block(TafseerBlock b) => Padding(
      padding: const EdgeInsets.only(bottom: NoorSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            b.type,
            textDirection: dir,
            style: TextStyle(
              color: p.accentText,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          if (b.ayahEnd > b.ayahStart && b.ayahStart >= 1)
            Text(
              l.tafseerCovers(b.ayahStart, b.ayahEnd),
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
          const SizedBox(height: 4),
          Text(b.text, textDirection: dir, style: bodyStyle),
        ],
      ),
    );

    final suraSection = suraBlocks.when(
      loading: () => const <Widget>[],
      error: (_, _) => [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => ref.invalidate(
              tafseerBlocksForSurahProvider((pack: pack.id, surah: surah)),
            ),
            child: Text(l.quranTryAgain),
          ),
        ),
      ],
      data: (v) => v.isEmpty
          ? const <Widget>[]
          : [
              Theme(
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  iconColor: p.accentText,
                  collapsedIconColor: p.accentText,
                  title: Text(
                    l.tafseerAboutSurah,
                    style: TextStyle(
                      color: p.accentText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  children: [for (final b in v) block(b)],
                ),
              ),
            ],
    );

    return NoorPanel(
      palette: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            pack.author,
            style: TextStyle(
              color: p.accentText,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 2),
          Text(info, style: TextStyle(color: p.muted, fontSize: 12)),
          const SizedBox(height: NoorSpacing.sm),
          ...suraSection,
          ayahBlocks.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: NoorSpacing.md),
              child: Center(child: CircularProgressIndicator.adaptive()),
            ),
            error: (_, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.tafseerCouldNotRead,
                  style: TextStyle(color: p.muted),
                ),
                TextButton(
                  onPressed: () => ref.invalidate(
                    tafseerBlocksForAyahProvider((
                      pack: pack.id,
                      surah: surah,
                      ayah: ayah,
                    )),
                  ),
                  child: Text(l.quranTryAgain),
                ),
              ],
            ),
            data: (v) => v.isEmpty
                ? Text(l.tafseerNoEntry, style: TextStyle(color: p.muted))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final b in v) block(b)],
                  ),
          ),
          const SizedBox(height: NoorSpacing.sm),
          Text(
            pack.attribution,
            style: TextStyle(color: p.muted, fontSize: 11, height: 1.4),
          ),
        ],
      ),
    );
  }
}
