import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_reader_palette.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/noor_backdrop.dart';
import '../../../shared/widgets/noor_panel.dart';
import '../data/surah_meta_data.dart';
import '../data/tafseer_blocks_providers.dart';
import '../data/tafseer_position.dart';
import '../data/tafseer_providers.dart';
import '../data/reader_settings.dart';
import '../data/translation_settings.dart'
    show isArabicLanguage, isUrduLanguage;
import 'ayah_source_panel.dart';
import 'quran_text_style.dart' show uthmaniFontFamily, uthmaniQuranStyle;
import 'tafseer_blocks_view.dart';

String _plain(String body, String format) =>
    format == 'html' ? body.replaceAll(RegExp(r'<[^>]*>'), '') : body;

/// Full-screen tafseer reader: pick a source, step through ayahs.
/// Shows only text from installed packs, exactly as stored.
class TafseerScreen extends ConsumerStatefulWidget {
  const TafseerScreen({
    super.key,
    required this.surah,
    required this.ayah,
    this.packId,
  });
  final int surah;
  final int ayah;

  /// Open this pack first when it is installed. Null means the first pack.
  final String? packId;

  @override
  ConsumerState<TafseerScreen> createState() => _TafseerScreenState();
}

class _TafseerScreenState extends ConsumerState<TafseerScreen> {
  late int _ayah = widget.ayah < 1 ? 1 : widget.ayah;
  late String? _packId = widget.packId;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = NoorReaderPalette.of(context);
    final n = widget.surah;

    if (n < 1 || n > surahMetaData.length) {
      return NoorBackdrop(
        palette: p,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(foregroundColor: p.accentText),
          body: Center(
            child: Text(
              l.readerSurahNotFound,
              style: TextStyle(color: p.muted),
            ),
          ),
        ),
      );
    }

    final meta = surahMetaData[n - 1];
    final count = meta.ayahs;
    final ayah = _ayah.clamp(1, count);
    final packsState = ref.watch(tafseerPacksProvider);
    final blocksState = ref.watch(tafseerBlocksPacksProvider);
    final packs = packsState.asData?.value ?? const <TafseerPack>[];
    final blockPacks =
        blocksState.asData?.value ?? const <TafseerBlocksPackInfo>[];
    TafseerPack? selected;
    for (final pk in packs) {
      if (pk.id == _packId) selected = pk;
    }
    TafseerBlocksPackInfo? selectedBlocks;
    for (final bp in blockPacks) {
      if (bp.id == _packId) selectedBlocks = bp;
    }
    if (selectedBlocks == null && selected == null) {
      // Prefer the bundled, fully attributed block edition when no source was
      // explicitly selected. Legacy imports remain available as alternatives.
      if (blockPacks.isNotEmpty) {
        selectedBlocks = blockPacks.first;
      } else if (packs.isNotEmpty && !blocksState.isLoading) {
        selected = packs.first;
      }
    }
    final shown = selected;
    final shownBlocks = selectedBlocks;
    if (shownBlocks != null) {
      final blocksId = shownBlocks.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          unawaited(
            ref.read(tafseerLastReadProvider.notifier).save(blocksId, n, ayah),
          );
        } catch (_) {
          // Saving the position is best effort and never blocks reading.
        }
      });
    }
    if (shown != null) {
      final shownId = shown.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          unawaited(
            ref.read(tafseerLastReadProvider.notifier).save(shownId, n, ayah),
          );
        } catch (_) {
          // Saving the position is best effort and never blocks reading.
        }
      });
    }

    return NoorBackdrop(
      palette: p,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          foregroundColor: p.accentText,
          title: Text(
            '${meta.transliteration} $n:$ayah',
            style: TextStyle(color: p.text, fontWeight: FontWeight.w700),
          ),
        ),
        body: shown == null && shownBlocks == null &&
                (packsState.isLoading || blocksState.isLoading)
            ? const Center(child: CircularProgressIndicator.adaptive())
            : shown == null &&
                  shownBlocks == null &&
                  (packsState.hasError || blocksState.hasError)
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(NoorSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l.tafseerCouldNotRead,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.muted),
                      ),
                      TextButton(
                        onPressed: () {
                          ref.invalidate(tafseerPacksProvider);
                          ref.invalidate(tafseerBlocksPacksProvider);
                        },
                        child: Text(l.quranTryAgain),
                      ),
                    ],
                  ),
                ),
              )
            : shown == null && shownBlocks == null
            ? _Empty(palette: p)
            : Column(
                children: [
                  SizedBox(
                    height: 52,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: NoorSpacing.md,
                      ),
                      children: [
                        for (final bp in blockPacks)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(bp.title),
                              selected: bp.id == shownBlocks?.id,
                              onSelected: (_) =>
                                  setState(() => _packId = bp.id),
                            ),
                          ),
                        for (final pk in packs)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(pk.author),
                              selected: pk.id == shown?.id,
                              onSelected: (_) =>
                                  setState(() => _packId = pk.id),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(NoorSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AyahSourcePanel(
                            surah: n,
                            ayah: ayah,
                            palette: p,
                            arabicStyle: uthmaniQuranStyle(
                              size: 28,
                              height: 2.0,
                            ),
                          ),
                          if (shown != null)
                            _Body(pack: shown, surah: n, ayah: ayah, palette: p)
                          else
                            TafseerBlocksBody(
                              pack: shownBlocks!,
                              surah: n,
                              ayah: ayah,
                              palette: p,
                            ),
                        ],
                      ),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          tooltip: l.readerPrevAyah,
                          icon: Icon(
                            Icons.chevron_left_rounded,
                            color: p.accentText,
                          ),
                          onPressed: ayah > 1
                              ? () => setState(() => _ayah = ayah - 1)
                              : null,
                        ),
                        Text(
                          '$ayah / $count',
                          style: TextStyle(color: p.accentText),
                        ),
                        IconButton(
                          tooltip: l.readerNextAyah,
                          icon: Icon(
                            Icons.chevron_right_rounded,
                            color: p.accentText,
                          ),
                          onPressed: ayah < count
                              ? () => setState(() => _ayah = ayah + 1)
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.palette});
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(NoorSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l.readerNoTafseer,
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.muted, height: 1.5),
            ),
            TextButton(
              onPressed: () => context.push('/more/sources'),
              child: Text(
                l.readerViewSources,
                style: TextStyle(color: palette.accentText),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.pack,
    required this.surah,
    required this.ayah,
    required this.palette,
  });
  final TafseerPack pack;
  final int surah;
  final int ayah;
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final urduFont = ref.watch(readerSettingsProvider).urduFont;
    final p = palette;
    final dir = pack.isRtl ? TextDirection.rtl : TextDirection.ltr;
    final entry = ref.watch(
      tafseerEntryProvider((pack: pack.id, surah: surah, ayah: ayah)),
    );
    final urdu = isUrduLanguage(pack.language);
    final arabic = isArabicLanguage(pack.language);
    final family = urdu
        ? (urduFont == UrduReaderFont.nastaliq
            ? 'NotoNastaliqUrdu'
            : 'NotoNaskhArabic')
        : (arabic ? uthmaniFontFamily : null);
    final big = urdu || arabic;
    final info = [pack.title, ?pack.publisher, ?pack.edition].join(' · ');

    return NoorPanel(
      palette: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            pack.author,
            textDirection: dir,
            style: TextStyle(
              color: p.accentText,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 2),
          Text(info, style: TextStyle(color: p.muted, fontSize: 12)),
          const SizedBox(height: NoorSpacing.sm),
          entry.when(
            loading: () => const SizedBox.shrink(),
            error: (e, s) =>
                Text(l.tafseerCouldNotRead, style: TextStyle(color: p.muted)),
            data: (e) {
              if (e == null) {
                return Text(l.tafseerNoEntry, style: TextStyle(color: p.muted));
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (e.isRange)
                    Text(
                      l.tafseerCovers(e.ayahStart, e.ayahEnd),
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  Text(
                    _plain(e.body, pack.textFormat),
                    textDirection: dir,
                    style: TextStyle(
                      color: p.text,
                      fontFamily: family,
                      fontSize: big ? 19 : 15,
                      height: big ? 2.0 : 1.55,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
