import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_reader_palette.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../audio/quran_audio_controller.dart';
import '../audio/quran_audio_sheet.dart';
import '../audio/quran_mini_player.dart';
import '../audio/word_timeline.dart';
import '../data/bookmark_providers.dart';
import '../data/quran_models.dart';
import '../../../core/content/script_editions.dart';
import '../../../core/content/font_registry.dart';
import '../../../core/content/content_providers.dart';
import '../../../core/fonts/indopak_font_download_service.dart';
import '../../../core/content/indopak_gateway_sync_service.dart';
import '../data/quran_providers.dart';
import '../data/quran_structure.dart';
import '../data/reader_settings.dart';
import '../data/reading_position.dart';
import '../data/surah_meta_data.dart';
import '../data/surah_meta_model.dart';
import '../data/tafseer_blocks_providers.dart';
import '../data/tafseer_inline.dart';
import '../data/tafseer_providers.dart';
import 'ayah_badge.dart';
import 'ayah_tafseer.dart';
import 'ayah_translations.dart';
import 'quran_ayah_presentation.dart';
import 'quran_text_style.dart';
import 'reader_content_switches.dart';
import 'translation_toggles.dart';

/// Used to open the previous surah at its last ayah (clamped on arrival).
const _lastAyahSentinel = 9999;

class SurahScreen extends ConsumerStatefulWidget {
  const SurahScreen({
    super.key,
    required this.number,
    this.initialAyah,
    this.passageStartAyah,
    this.passageEndAyah,
    this.episodeId,
  });
  final int number;
  final int? initialAyah;
  /// When set, reuse the normal reader UI but expose only this recording's passage.
  final int? passageStartAyah;
  final int? passageEndAyah;
  final String? episodeId;

  @override
  ConsumerState<SurahScreen> createState() => _SurahScreenState();
}

class _SurahScreenState extends ConsumerState<SurahScreen> {
  late int _ayah;
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    QuranAudioController.instance.addListener(_onAudio);
    final last = ref.read(lastReadProvider);
    _ayah = widget.initialAyah ??
        widget.passageStartAyah ??
        (last != null && last.surah == widget.number ? last.ayah : 1);
    if (_ayah < 1) _ayah = 1;
    if (widget.passageStartAyah != null && _ayah < widget.passageStartAyah!) {
      _ayah = widget.passageStartAyah!;
    }
    if (widget.passageEndAyah != null && _ayah > widget.passageEndAyah!) {
      _ayah = widget.passageEndAyah!;
    }
  }

  void _persist(int a) =>
      unawaited(ref.read(lastReadProvider.notifier).save(widget.number, a));

  @override
  void dispose() {
    QuranAudioController.instance.removeListener(_onAudio);
    super.dispose();
  }

  void _onAudio() {
    if (!mounted) return;
    final audio = QuranAudioController.instance;
    if (audio.playingSurah != widget.number) {
      // Playback can stop or switch to another Surah. Rebuild so the live
      // Taraweeh banner and recited-Ayah decoration are cleared immediately.
      setState(() {});
      return;
    }
    if (widget.episodeId != null && audio.playingExternalId != widget.episodeId) {
      return;
    }
    final ayah = audio.currentAyah;
    if (ayah == null ||
        (widget.passageStartAyah != null && ayah < widget.passageStartAyah!) ||
        (widget.passageEndAyah != null && ayah > widget.passageEndAyah!) ||
        ayah == _ayah) {
      // Rebuild the live status even when playback has entered a verified
      // timing gap or the first synchronized Ayah matches the opening route.
      setState(() {});
      return;
    }
    // Live Taraweeh tracking is a listening aid, not a reading-progress
    // action. Keep the reader following the recited Ayah without overwriting
    // the user's last-read position.
    _setAyah(ayah, persist: !audio.isExternalPlayback);
  }

  void _setAyah(int a, {bool persist = true}) {
    if (a == _ayah) return;
    setState(() => _ayah = a);
    if (persist) _persist(a);
  }

  Future<void> _toggleBookmark(bool marked) async {
    final repo = ref.read(bookmarkRepositoryProvider);
    if (marked) {
      await repo.remove(widget.number, _ayah);
    } else {
      await repo.add(widget.number, _ayah);
    }
    ref.invalidate(bookmarksProvider);
  }

  void _note(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _copy(
    Ayah ayah,
    SurahMeta meta, {
    String? openingBismillah,
    String editionId = tanzilEditionId,
  }) async {
    final ayahText = tanzilAyahBodyForDisplay(ayah.text, openingBismillah);
    final sourceCredit = editionId == qfIndopakEditionId
        ? 'Quran text: Quran Foundation (Content Sync)\n$qfFontCredit'
        : 'Quran text: Tanzil Project (tanzil.net)';
    final text =
        '$ayahText\n\n'
        '${meta.transliteration} ${ayah.surah}:${ayah.number}\n'
        '$sourceCredit';
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      _note(
        AppLocalizations.of(
          context,
        ).readerCopied('${meta.transliteration} ${ayah.surah}:${ayah.number}'),
      );
    }
  }

  Future<void> _openTafseer(int surah, int ayah) async {
    var hasPacks = false;
    try {
      hasPacks = (await ref.read(tafseerBlocksPacksProvider.future)).isNotEmpty;
    } catch (_) {
      // A failure in one storage format must not hide the other installed packs.
    }
    try {
      hasPacks =
          (await ref.read(tafseerPacksProvider.future)).isNotEmpty || hasPacks;
    } catch (_) {
      // Legacy packs are optional when the block-based edition is available.
    }
    if (!mounted) return;
    if (!hasPacks) {
      _note(AppLocalizations.of(context).readerNoTafseer);
      return;
    }
    final inline = ref.read(tafseerInlineProvider);
    final selectedPack = inline.enabled ? inline.packId : null;
    final location = selectedPack == null
        ? '/quran/tafseer/$surah/$ayah'
        : '/quran/tafseer/$surah/$ayah?pack=${Uri.encodeQueryComponent(selectedPack)}';
    await context.push(location);
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _SettingsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = NoorReaderPalette.of(context);
    final n = widget.number;
    final gradient = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [p.bgTop, p.bgBottom],
      ),
    );

    if (n < 1 || n > surahMetaData.length) {
      return DecoratedBox(
        decoration: gradient,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(foregroundColor: p.accentText),
          body: Center(
            child: Text(
              AppLocalizations.of(context).readerSurahNotFound,
              style: TextStyle(color: p.muted),
            ),
          ),
        ),
      );
    }

    final l = AppLocalizations.of(context);
    final meta = surahMetaData[n - 1];
    final settings = ref.watch(readerSettingsProvider);
    final indopakReady = ref
        .watch(indopakEditionInstalledProvider)
        .maybeWhen(data: (v) => v, orElse: () => false);
    final activeEditionId =
        settings.scriptEditionId == qfIndopakEditionId && indopakReady
        ? qfIndopakEditionId
        : tanzilEditionId;
    final ayahs = ref.watch(
      surahAyahsForEditionProvider((surah: n, editionId: activeEditionId)),
    );
    // The canonical Bismillah is used to identify the exact prefix in each
    // surah's own first ayah; surahs 95 and 97 have a distinct idgham form.
    // The split Bismillah behavior is specific to the bundled Tanzil
    // edition. IndoPak text is rendered as supplied, without duplicating its
    // first verse as a separate opening line.
    final bismillah = activeEditionId == tanzilEditionId
        ? ref.watch(bismillahProvider).maybeWhen(
            data: (v) => v,
            orElse: () => null,
          )
        : null;
    final continuous = settings.mode == ReadingMode.continuous;
    final bookmarks = ref
        .watch(bookmarksProvider)
        .maybeWhen(data: (v) => v, orElse: () => const <Bookmark>[]);
    final marked = bookmarks.any((b) => b.surah == n && b.ayah == _ayah);
    final header = _SurahHeader(
      meta: meta,
      ayahsWord: l.versesWord,
      ayah: _ayah,
    );

    return DecoratedBox(
      decoration: gradient,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          foregroundColor: p.accentText,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(readerSwitchesHeight),
            child: ReaderContentSwitches(
              accent: p.accentText,
              text: p.text,
              muted: p.muted,
            ),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                meta.transliteration,
                style: TextStyle(
                  color: p.text,
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
              ),
              Text(
                '$n:$_ayah',
                style: TextStyle(
                  color: p.accentText,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Quran recitation',
              icon: Icon(Icons.headphones_rounded, color: p.accentText),
              onPressed: () => showQuranAudioSheet(
                context,
                surah: n,
                ayah: _ayah,
                onAyahChanged: _setAyah,
                onPlaybackStarted: (surah, ayah) {
                  if (surah != n) {
                    unawaited(context.push('/quran/surah/$surah?ayah=$ayah'));
                    return;
                  }
                  _setAyah(
                    ayah,
                    persist: !QuranAudioController.instance.isExternalPlayback,
                  );
                },
                onTaraweehPlaybackStarted: (surah, start, end, episodeId) {
                  if (context.mounted) {
                    context.push(
                      '/quran/surah/$surah?ayah=$start&passageStart=$start&passageEnd=$end&episode=${Uri.encodeQueryComponent(episodeId)}',
                    );
                  }
                },
              ),
            ),
            IconButton(
              tooltip: marked
                  ? AppLocalizations.of(context).readerBookmarkRemove
                  : AppLocalizations.of(context).readerBookmarkAyah(_ayah),
              icon: Icon(
                marked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              ),
              onPressed: () => unawaited(_toggleBookmark(marked)),
            ),
            IconButton(
              tooltip: AppLocalizations.of(context).readerReadingSettings,
              icon: const Icon(Icons.text_fields_rounded),
              onPressed: _openSettings,
            ),
          ],
        ),
        bottomNavigationBar: const QuranMiniPlayer(),
        body: Column(
          children: [
            if (QuranAudioController.instance.isExternalPlayback &&
                QuranAudioController.instance.playingSurah == n &&
                (widget.episodeId == null ||
                    QuranAudioController.instance.playingExternalId == widget.episodeId) &&
                QuranAudioController.instance.hasTiming)
              _LiveJamaatBanner(ayah: QuranAudioController.instance.currentAyah),
            Expanded(
              child: ayahs.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(NoorSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.menu_book_outlined, color: p.muted, size: 32),
                  const SizedBox(height: NoorSpacing.sm),
                  Text(
                    l.quranLoadError,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.muted, height: 1.5),
                  ),
                  const SizedBox(height: NoorSpacing.md),
                  FilledButton.icon(
                    onPressed: () => ref.invalidate(
                      surahAyahsForEditionProvider((
                        surah: n,
                        editionId: activeEditionId,
                      )),
                    ),
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l.quranTryAgain),
                  ),
                ],
              ),
            ),
          ),
          data: (list) {
            if (list.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(NoorSpacing.lg),
                  child: Text(
                    l.quranNotInstalled,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.muted, height: 1.5),
                  ),
                ),
              );
            }
            final openingBismillah =
                bismillah == null || settings.scriptEditionId != tanzilEditionId
                ? null
                : tanzilOpeningBismillah(
                    surah: n,
                    firstAyahText: list.first.text,
                    standardBismillah: bismillah,
                  );
            final passageStart = widget.passageStartAyah ?? 1;
            final passageEnd = widget.passageEndAyah ?? list.length;
            final visibleAyahs = widget.passageStartAyah == null
                ? list
                : list.where((item) => item.number >= passageStart && item.number <= passageEnd).toList(growable: false);
            if (visibleAyahs.isEmpty || visibleAyahs.length != passageEnd - passageStart + 1) {
              return const Center(child: Text('The selected Taraweeh passage is unavailable.'));
            }
            final localAyah = (_ayah - passageStart + 1).clamp(1, visibleAyahs.length);
            if (!_opened) {
              _opened = true;
              if (_ayah > list.length) _ayah = list.length;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted &&
                    !QuranAudioController.instance.isExternalPlayback) {
                  _persist(_ayah);
                }
              });
            }
            if (continuous) {
              final audio = QuranAudioController.instance;
              final playbackMatches = widget.episodeId == null ||
                  (audio.isExternalPlayback && audio.playingExternalId == widget.episodeId);
              final highlightedAyah = audio.isExternalPlayback &&
                      audio.playingSurah == n && playbackMatches
                  ? audio.currentAyah
                  : _ayah;
              return _ContinuousView(
                ayahs: visibleAyahs,
                current: localAyah,
                highlightedAyah: highlightedAyah,
                size: settings.arabicSize,
                height: settings.lineHeight,
                scriptEditionId: activeEditionId,
                wordHighlightEnabled: settings.wordHighlightEnabled,
                episodeId: widget.episodeId,
                bismillah: openingBismillah,
                credit: activeEditionId == qfIndopakEditionId
                    ? 'Quran text: Quran Foundation (Content Sync)'
                    : l.quranCredit,
                header: header,
                onVisibleAyah: (local) => _setAyah(
                  local + passageStart - 1,
                  persist: widget.passageStartAyah == null,
                ),
              );
            }
            final index = localAyah;
            return _AyahView(
              ayahs: visibleAyahs,
              surah: n,
              current: localAyah,
              size: settings.arabicSize,
              height: settings.lineHeight,
              scriptEditionId: activeEditionId,
              bismillah: openingBismillah,
              header: header,
              marked: marked,
              wordHighlightEnabled: settings.wordHighlightEnabled,
              episodeId: widget.episodeId,
              onSelect: (local) => _setAyah(
                local + passageStart - 1,
                persist: widget.passageStartAyah == null,
              ),
              onBookmark: () => unawaited(_toggleBookmark(marked)),
              onCopy: () => unawaited(
                _copy(
                  visibleAyahs[index - 1],
                  meta,
                  openingBismillah: visibleAyahs[index - 1].number == 1 ? openingBismillah : null,
                  editionId: activeEditionId,
                ),
              ),
              onPlay: () => showQuranAudioSheet(
                context,
                surah: n,
                ayah: visibleAyahs[index - 1].number,
                onAyahChanged: _setAyah,
                onPlaybackStarted: (surah, ayah) {
                  if (surah != n) {
                    unawaited(context.push('/quran/surah/$surah?ayah=$ayah'));
                  } else {
                    _setAyah(
                      ayah,
                      persist: !QuranAudioController.instance.isExternalPlayback,
                    );
                  }
                },
                onTaraweehPlaybackStarted: (
                  surah,
                  startAyah,
                  endAyah,
                  episodeId,
                ) {
                  if (!mounted) return;
                  unawaited(
                    context.push(
                      '/quran/surah/$surah'
                      '?ayah=$startAyah'
                      '&passageStart=$startAyah'
                      '&passageEnd=$endAyah'
                      '&episode=${Uri.encodeComponent(episodeId)}',
                    ),
                  );
                },
              ),
              onTafseer: () => unawaited(_openTafseer(n, visibleAyahs[index - 1].number)),
              onPrevSurah: widget.passageStartAyah == null && n > 1
                  ? () => context.pushReplacement(
                      '/quran/surah/${n - 1}?ayah=$_lastAyahSentinel',
                    )
                  : null,
              onNextSurah: widget.passageStartAyah == null && n < 114
                  ? () =>
                        context.pushReplacement('/quran/surah/${n + 1}?ayah=1')
                  : null,
            );
          },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveJamaatBanner extends StatelessWidget {
  const _LiveJamaatBanner({required this.ayah});

  final int? ayah;

  @override
  Widget build(BuildContext context) {
    final palette = NoorReaderPalette.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
        NoorSpacing.md,
        NoorSpacing.sm,
        NoorSpacing.md,
        0,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: NoorSpacing.md,
        vertical: NoorSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF176B4D).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(NoorRadius.card),
        border: Border.all(
          color: const Color(0xFF27966B).withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.graphic_eq_rounded, color: Color(0xFF27966B)),
          const SizedBox(width: NoorSpacing.sm),
          Expanded(
            child: Text(
              ayah == null
                  ? 'Live Jamaat / Taraweeh · Between Ayahs'
                  : 'Live Jamaat / Taraweeh · Now reciting Ayah $ayah',
              style: TextStyle(
                color: palette.text,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const Icon(Icons.auto_awesome_rounded, color: Color(0xFF27966B)),
        ],
      ),
    );
  }
}

class _SurahHeader extends StatelessWidget {
  const _SurahHeader({
    required this.meta,
    required this.ayahsWord,
    required this.ayah,
  });
  final SurahMeta meta;
  final String ayahsWord;
  final int ayah;

  @override
  Widget build(BuildContext context) {
    // The band stays emerald in light mode too.
    const b = NoorReaderPalette.dark;
    final a = ayah.clamp(1, meta.ayahs);
    final juz = juzOf(meta.number, a);
    final page = pageOf(meta.number, a);
    return Container(
      margin: const EdgeInsets.only(bottom: NoorSpacing.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [b.makkiBg, b.bgTop],
        ),
        borderRadius: BorderRadius.circular(NoorRadius.card),
        border: Border.all(color: b.accent.withValues(alpha: 0.6)),
        boxShadow: NoorShadows.soft(Theme.of(context).brightness),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                Text(
                  meta.arabic,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: uthmaniFontFamily,
                    fontFamilyFallback: const <String>[],
                    fontSize: 32,
                    height: 1.6,
                    color: b.accentText,
                  ),
                ),
                Text(
                  '${meta.english} · ${meta.medinan ? AppLocalizations.of(context).typeMadani : AppLocalizations.of(context).typeMakki} · '
                  '${meta.ayahs} $ayahsWord',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: b.text.withValues(alpha: 0.85),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Container(height: 1, color: b.line),
          Row(
            children: [
              _StripCell(
                key: const ValueKey('strip-juz'),
                label: AppLocalizations.of(context).readerJuz,
                value: '$juz',
                palette: b,
              ),
              Container(width: 1, height: 34, color: b.line),
              _StripCell(
                key: const ValueKey('strip-page'),
                label: AppLocalizations.of(context).readerPage,
                value: '$page',
                palette: b,
              ),
              Container(width: 1, height: 34, color: b.line),
              _StripCell(
                key: const ValueKey('strip-ayah'),
                label: AppLocalizations.of(context).readerAyah,
                value: '$a',
                palette: b,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StripCell extends StatelessWidget {
  const _StripCell({
    super.key,
    required this.label,
    required this.value,
    required this.palette,
  });
  final String label;
  final String value;
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        label: '$label $value',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: palette.accentText,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(color: palette.muted, fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Parchment extends StatelessWidget {
  const _Parchment({required this.palette, required this.child});
  final NoorReaderPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(NoorSpacing.md),
      decoration: BoxDecoration(
        color: p.parchment,
        borderRadius: BorderRadius.circular(NoorRadius.card),
        border: Border.all(color: p.accent.withValues(alpha: 0.55)),
        boxShadow: NoorShadows.soft(Theme.of(context).brightness),
      ),
      child: child,
    );
  }
}

class _ContinuousView extends StatefulWidget {
  const _ContinuousView({
    required this.ayahs,
    required this.current,
    required this.highlightedAyah,
    required this.size,
    required this.height,
    required this.scriptEditionId,
    required this.wordHighlightEnabled,
    this.episodeId,
    required this.bismillah,
    required this.credit,
    required this.header,
    required this.onVisibleAyah,
  });
  final List<Ayah> ayahs;
  final int current;
  /// Null while a synchronized external recording is between marked Ayahs.
  final int? highlightedAyah;
  final double size;
  final double height;
  final String scriptEditionId;
  final bool wordHighlightEnabled;
  final String? episodeId;
  final String? bismillah;
  final String credit;
  final Widget header;
  final ValueChanged<int> onVisibleAyah;

  @override
  State<_ContinuousView> createState() => _ContinuousViewState();
}

class _ContinuousViewState extends State<_ContinuousView> {
  final _viewKey = GlobalKey();
  final _controller = ScrollController();

  /// Keys are created only for tiles the list actually builds.
  final _keys = <int, GlobalKey>{};

  /// True while the saved ayah is being scrolled into view, so the scroll
  /// notifications of that jump never overwrite the saved position.
  bool _revealing = false;
  bool _userHasScrolled = false;
  int _lastPlaybackSession = 0;

  GlobalKey _keyFor(int i) => _keys.putIfAbsent(i, () => GlobalKey());

  @override
  void initState() {
    super.initState();
    _lastPlaybackSession = QuranAudioController.instance.playbackSession;
    QuranAudioController.instance.addListener(_onAudioChanged);
    _scheduleReveal(force: true);
  }

  void _onAudioChanged() {
    final audio = QuranAudioController.instance;
    if (audio.playingSurah == widget.ayahs.first.surah &&
        audio.playbackSession != _lastPlaybackSession) {
      _userHasScrolled = false;
      _scheduleReveal(force: true);
    }
    _lastPlaybackSession = audio.playbackSession;
  }

  @override
  void didUpdateWidget(_ContinuousView old) {
    super.didUpdateWidget(old);
    if (old.ayahs.first.surah != widget.ayahs.first.surah) {
      _userHasScrolled = false;
      _scheduleReveal(force: true);
    } else if (old.current != widget.current ||
        old.size != widget.size ||
        old.height != widget.height) {
      _scheduleReveal();
    }
  }

  @override
  void dispose() {
    QuranAudioController.instance.removeListener(_onAudioChanged);
    _controller.dispose();
    super.dispose();
  }

  /// Re-anchors the scroll position to the current ayah after a layout change.
  /// A tile that is not built yet has no context, so the list first jumps to
  /// an estimated offset and retries until the tile exists.
  void _scheduleReveal({bool force = false}) {
    if (_userHasScrolled && !force) return;
    _revealing = true;
    _reveal(0);
  }

  void _reveal(int attempt) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_userHasScrolled) {
        _revealing = false;
        return;
      }
      final target = widget.current - 1;
      final ctx = _keys[target]?.currentContext;
      if (ctx != null) {
        final view = _viewKey.currentContext?.findRenderObject();
        final o = ctx.findRenderObject();
        final atEnd =
            _controller.hasClients &&
            _controller.position.pixels >=
                _controller.position.maxScrollExtent - 1;
        if (view is RenderBox && o is RenderBox && o.attached) {
          final top = o.localToGlobal(Offset.zero, ancestor: view).dy;
          if (top.abs() < 2 || atEnd) {
            _revealing = false;
            return;
          }
        }
        if (attempt >= 8) {
          _revealing = false;
          return;
        }
        Scrollable.ensureVisible(ctx, alignment: 0);
        WidgetsBinding.instance.scheduleFrame();
        _reveal(attempt + 1);
        return;
      }
      if (attempt >= 8 || !_controller.hasClients) {
        _revealing = false;
        return;
      }
      final pos = _controller.position;
      final total = widget.ayahs.length;
      var next = pos.maxScrollExtent * target / total;
      if ((next - pos.pixels).abs() < 1) {
        final fv = _firstVisible();
        final dir = fv != null && fv - 1 > target ? -1 : 1;
        next = pos.pixels + dir * pos.viewportDimension;
      }
      _controller.jumpTo(next.clamp(0.0, pos.maxScrollExtent));
      WidgetsBinding.instance.scheduleFrame();
      _reveal(attempt + 1);
    });
  }

  int? _firstVisible() {
    final view = _viewKey.currentContext?.findRenderObject();
    if (view is! RenderBox) return null;

    int? first;
    for (final entry in _keys.entries) {
      final i = entry.key;
      if (first != null && i >= first) continue;

      final o = entry.value.currentContext?.findRenderObject();
      if (o is! RenderBox || !o.attached) continue;

      final top = o.localToGlobal(Offset.zero, ancestor: view).dy;
      final bottom = top + o.size.height;
      final intersectsViewport = top < view.size.height - 8 && bottom > 8;

      if (intersectsViewport) first = i;
    }
    return first == null ? null : first + 1;
  }

  @override
  Widget build(BuildContext context) {
    final p = NoorReaderPalette.of(context);
    final style = quranTextStyle(
      editionId: widget.scriptEditionId,
      size: widget.size,
      height: widget.height,
    ).copyWith(color: p.parchmentText);
    const h = EdgeInsets.symmetric(horizontal: NoorSpacing.md);
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n is UserScrollNotification &&
            n.direction != ScrollDirection.idle) {
          _userHasScrolled = true;
          _revealing = false;
        }
        if (n is! ScrollEndNotification || _revealing || n.depth != 0) {
          return false;
        }
        // The notification fires before the new position is laid out, so
        // measure after the next frame.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _revealing) return;
          final a = _firstVisible();
          if (a != null) widget.onVisibleAyah(a);
        });
        WidgetsBinding.instance.scheduleFrame();
        return false;
      },
      child: CustomScrollView(
        key: _viewKey,
        controller: _controller,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              NoorSpacing.md,
              NoorSpacing.md,
              NoorSpacing.md,
              0,
            ),
            sliver: SliverToBoxAdapter(child: widget.header),
          ),
          SliverPadding(
            padding: h,
            sliver: SliverToBoxAdapter(
              child: _ParchmentBand(
                palette: p,
                position: _BandPosition.top,
                child: widget.bismillah == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: ListenableBuilder(
                          listenable: QuranAudioController.instance,
                          builder: (context, _) {
                            final audio = QuranAudioController.instance;
                            final bismillahAyah =
                                widget.ayahs.first.surah == 1 ? 1 : 0;
                            return _timedArabicText(
                              text: widget.bismillah!,
                              style: style,
                              activeWord: audio.playingSurah ==
                                      widget.ayahs.first.surah
                                  ? audio.currentWord
                                  : null,
                              ayah: bismillahAyah,
                              expectedWordCount: audio.wordTimeline
                                  ?.wordCountForAyah(bismillahAyah),
                              enabled: widget.wordHighlightEnabled,
                              textAlign: TextAlign.center,
                            );
                          },
                        ),
                      ),
              ),
            ),
          ),
          SliverPadding(
            padding: h,
            sliver: SliverList.builder(
              itemCount: widget.ayahs.length,
              itemBuilder: (context, i) => _ParchmentBand(
                palette: p,
                position: _BandPosition.middle,
                child: _AyahTile(
                  key: _keyFor(i),
                  ayah: widget.ayahs[i],
                  openingBismillah: widget.ayahs[i].number == 1 ? widget.bismillah : null,
                  style: style,
                  palette: p,
                  selected: widget.highlightedAyah == widget.ayahs[i].number,
                  wordHighlightEnabled: widget.wordHighlightEnabled,
                  episodeId: widget.episodeId,
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: h,
            sliver: SliverToBoxAdapter(
              child: _ParchmentBand(
                palette: p,
                position: _BandPosition.bottom,
                child: const SizedBox.shrink(),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              NoorSpacing.md,
              0,
              NoorSpacing.md,
              NoorSpacing.md,
            ),
            sliver: SliverToBoxAdapter(
              child: _Credit(text: widget.credit, palette: p),
            ),
          ),
        ],
      ),
    );
  }
}

enum _BandPosition { top, middle, bottom }

/// One slice of the parchment card. The list is lazy, so the card is drawn in
/// slices: rounded caps at both ends, plain side borders in between. The cap
/// edge that touches the list is cropped by one border width so no line
/// shows at the seam.
class _ParchmentBand extends StatelessWidget {
  const _ParchmentBand({
    required this.palette,
    required this.position,
    required this.child,
  });
  final NoorReaderPalette palette;
  final _BandPosition position;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final edge = BorderSide(color: p.accent.withValues(alpha: 0.55));
    const r = Radius.circular(NoorRadius.card);
    final top = position == _BandPosition.top;
    final bottom = position == _BandPosition.bottom;
    final box = Container(
      width: double.infinity,
      constraints: BoxConstraints(
        minHeight: top || bottom ? NoorRadius.card : 0,
      ),
      padding: EdgeInsets.fromLTRB(
        NoorSpacing.md,
        top ? NoorSpacing.md : 0,
        NoorSpacing.md,
        bottom ? NoorSpacing.md : 0,
      ),
      decoration: BoxDecoration(
        color: p.parchment,
        borderRadius: top
            ? const BorderRadius.vertical(top: r)
            : bottom
            ? const BorderRadius.vertical(bottom: r)
            : null,
        border: top || bottom
            ? Border.all(color: edge.color)
            : Border(left: edge, right: edge),
      ),
      child: child,
    );
    if (position == _BandPosition.middle) return box;
    return ClipRect(
      clipper: _SeamClipper(cropBottom: top),
      child: box,
    );
  }
}

class _SeamClipper extends CustomClipper<Rect> {
  const _SeamClipper({required this.cropBottom});
  final bool cropBottom;

  @override
  Rect getClip(Size s) => cropBottom
      ? Rect.fromLTRB(0, 0, s.width, s.height - 1)
      : Rect.fromLTRB(0, 1, s.width, s.height);

  @override
  bool shouldReclip(_SeamClipper old) => old.cropBottom != cropBottom;
}

const _recitedGreen = Color(0xFF1E8E4E);

Widget _timedArabicText({
  required String text,
  required TextStyle style,
  required WordSpan? activeWord,
  required int ayah,
  required int? expectedWordCount,
  required bool enabled,
  TextAlign? textAlign,
}) {
  final tokens = text.trim().split(RegExp(r'\s+'));
  final positionsMatch = expectedWordCount != null &&
      expectedWordCount == tokens.length;
  final activeIndex = enabled &&
          positionsMatch &&
          activeWord != null &&
          activeWord.ayah == ayah
      ? activeWord.position - 1
      : -1;
  final isTimingUncertain = activeWord?.isTimingUncertain ?? false;
  return Text.rich(
    TextSpan(
      children: [
        for (var i = 0; i < tokens.length; i++)
          TextSpan(
            text: i == tokens.length - 1 ? tokens[i] : '${tokens[i]} ',
            style: i == activeIndex
                ? style.copyWith(
                    backgroundColor: isTimingUncertain
                        ? const Color(0xFFFFD98A).withValues(alpha: 0.55)
                        : _recitedGreen.withValues(alpha: 0.28),
                    color: isTimingUncertain
                        ? const Color(0xFF8A5200)
                        : _recitedGreen,
                    decoration: isTimingUncertain
                        ? TextDecoration.underline
                        : TextDecoration.none,
                    decorationColor: const Color(0xFFB87912),
                  )
                : style,
          ),
      ],
    ),
    textAlign: textAlign,
    textDirection: TextDirection.rtl,
  );
}


class _AyahTile extends StatelessWidget {
  const _AyahTile({
    super.key,
    required this.ayah,
    required this.openingBismillah,
    required this.style,
    required this.palette,
    required this.selected,
    required this.wordHighlightEnabled,
    this.episodeId,
  });
  final Ayah ayah;
  final String? openingBismillah;
  final TextStyle style;
  final NoorReaderPalette palette;
  final bool selected;
  final bool wordHighlightEnabled;
  final String? episodeId;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final audio = QuranAudioController.instance;
    return ListenableBuilder(
      listenable: audio,
      builder: (context, _) {
        // Keep the whole Ayah visibly active while word-level timing is
        // running. Word highlighting supplements the recited-Ayah state; it
        // must not suppress the only visible Ayah-level synchronization cue.
        final playbackMatches = episodeId == null
            ? audio.playingSurah == ayah.surah
            : audio.isExternalPlayback &&
                audio.playingExternalId == episodeId &&
                audio.playingSurah == ayah.surah;
        final recited = playbackMatches && audio.currentAyah == ayah.number;
        final showSelected = selected && !recited;
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                color: recited
                    ? _recitedGreen.withValues(alpha: 0.16)
                    : showSelected
                    ? p.accent.withValues(alpha: 0.12)
                    : Colors.transparent,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _timedArabicText(
                                text: tanzilAyahBodyForDisplay(
                                  ayah.text,
                                  openingBismillah,
                                ),
                                style: style,
                                activeWord: playbackMatches ? audio.currentWord : null,
                                ayah: ayah.number,
                                expectedWordCount: audio.wordTimeline?.wordCountForAyah(ayah.number),
                                enabled: wordHighlightEnabled,
                              ),
                            ),
                            const SizedBox(width: 10),
                            AyahBadge(number: ayah.number, palette: p),
                          ],
                        ),
                      ),
                      AyahTranslations(
                        surah: ayah.surah,
                        ayah: ayah.number,
                        palette: p,
                      ),
                      AyahTafseer(
                        surah: ayah.surah,
                        ayah: ayah.number,
                        palette: p,
                        card: false,
                      ),
                    ],
                  ),
                ),
              ),
              if (recited)
                const Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 4,
                  child: ColoredBox(color: _recitedGreen),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _AyahView extends StatelessWidget {
  const _AyahView({
    required this.ayahs,
    required this.surah,
    required this.current,
    required this.size,
    required this.height,
    required this.scriptEditionId,
    required this.bismillah,
    required this.header,
    required this.marked,
    required this.wordHighlightEnabled,
    this.episodeId,
    required this.onSelect,
    required this.onBookmark,
    required this.onCopy,
    required this.onPlay,
    required this.onTafseer,
    required this.onPrevSurah,
    required this.onNextSurah,
  });
  final List<Ayah> ayahs;
  final int surah;
  final int current;
  final double size;
  final double height;
  final String scriptEditionId;
  final String? bismillah;
  final Widget header;
  final bool marked;
  final bool wordHighlightEnabled;
  final String? episodeId;
  final ValueChanged<int> onSelect;
  final VoidCallback onBookmark;
  final VoidCallback onCopy;
  final VoidCallback onPlay;
  final VoidCallback onTafseer;
  final VoidCallback? onPrevSurah;
  final VoidCallback? onNextSurah;

  Future<void> _jump(BuildContext context) async {
    final target = await showDialog<int>(
      context: context,
      builder: (_) => _JumpDialog(count: ayahs.length),
    );
    if (target != null) onSelect(target);
  }

  @override
  Widget build(BuildContext context) {
    final p = NoorReaderPalette.of(context);
    final audio = QuranAudioController.instance;
    final count = ayahs.length;
    final ayah = ayahs[(current.clamp(1, count)) - 1];
    final style = quranTextStyle(
      editionId: scriptEditionId,
      size: size,
      height: height,
    ).copyWith(color: p.parchmentText);
    final playbackMatches = episodeId == null ||
        (audio.isExternalPlayback && audio.playingExternalId == episodeId);
    final isLiveRecited = audio.isExternalPlayback &&
        playbackMatches &&
        audio.playingSurah == surah &&
        audio.currentAyah == ayah.number;
    final bismillahAyah = surah == 1 ? 1 : 0;
    final VoidCallback? prev = current > 1
        ? () => onSelect(current - 1)
        : onPrevSurah;
    final VoidCallback? next = current < count
        ? () => onSelect(current + 1)
        : onNextSurah;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(NoorSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                if (isLiveRecited)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: NoorSpacing.xs),
                    padding: const EdgeInsets.symmetric(
                      horizontal: NoorSpacing.md,
                      vertical: NoorSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: _recitedGreen.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(NoorRadius.card),
                      border: Border.all(
                        color: _recitedGreen.withValues(alpha: 0.65),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.graphic_eq_rounded,
                          color: _recitedGreen,
                          size: 18,
                        ),
                        SizedBox(width: NoorSpacing.sm),
                        Expanded(
                          child: Text(
                            'NOW RECITING · LIVE TARAWEEH HIGHLIGHT',
                            style: TextStyle(
                              color: _recitedGreen,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.35,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(NoorRadius.card),
                    border: Border.all(
                      color: isLiveRecited
                          ? _recitedGreen
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: _Parchment(
                    palette: p,
                    child: Column(
                    children: [
                      if (ayah.number == 1 && bismillah != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: ListenableBuilder(
                            listenable: audio,
                            builder: (context, _) => _timedArabicText(
                              text: bismillah!,
                              style: style,
                              activeWord: playbackMatches && audio.playingSurah == surah
                                  ? audio.currentWord
                                  : null,
                              ayah: bismillahAyah,
                              expectedWordCount: audio.wordTimeline
                                  ?.wordCountForAyah(bismillahAyah),
                              enabled: wordHighlightEnabled,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ListenableBuilder(
                        listenable: audio,
                        builder: (context, _) => _timedArabicText(
                          text: tanzilAyahBodyForDisplay(ayah.text, bismillah),
                          style: style,
                          activeWord: audio.playingSurah == surah
                              ? audio.currentWord
                              : null,
                          ayah: ayah.number,
                          expectedWordCount: audio.wordTimeline?.wordCountForAyah(ayah.number),
                          enabled: wordHighlightEnabled,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 12),
                      AyahBadge(number: ayah.number, palette: p, size: 48),
                    ],
                  ),
                ),
                ),
                const SizedBox(height: NoorSpacing.md),
                AyahTranslations(
                  surah: surah,
                  ayah: ayah.number,
                  palette: p,
                  card: true,
                  whenEmpty: _TranslationSlot(palette: p),
                ),
                AyahTafseer(surah: surah, ayah: ayah.number, palette: p),
              ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: p.line)),
          ),
          child: SafeArea(
            top: false,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      _Action(
                        icon: Icons.play_circle_outline_rounded,
                        label: AppLocalizations.of(context).readerPlay,
                        color: p.muted,
                        onTap: onPlay,
                      ),
                      _Action(
                        icon: marked
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        label: AppLocalizations.of(context).readerBookmark,
                        color: marked ? p.accent : p.accentText,
                        onTap: onBookmark,
                      ),
                      _Action(
                        icon: Icons.copy_rounded,
                        label: AppLocalizations.of(context).readerCopy,
                        color: p.accentText,
                        onTap: onCopy,
                      ),
                      _Action(
                        icon: Icons.menu_book_outlined,
                        label: AppLocalizations.of(context).readerTafseer,
                        color: p.muted,
                        onTap: onTafseer,
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        tooltip: current > 1
                            ? AppLocalizations.of(context).readerPrevAyah
                            : AppLocalizations.of(context).readerPrevSurah,
                        icon: Icon(
                          Icons.chevron_left_rounded,
                          color: p.accentText,
                        ),
                        onPressed: prev,
                      ),
                      TextButton(
                        onPressed: () => _jump(context),
                        child: Text(
                          '${ayah.number} / $count',
                          style: TextStyle(color: p.accentText),
                        ),
                      ),
                      IconButton(
                        tooltip: current < count
                            ? AppLocalizations.of(context).readerNextAyah
                            : AppLocalizations.of(context).readerNextSurah,
                        icon: Icon(
                          Icons.chevron_right_rounded,
                          color: p.accentText,
                        ),
                        onPressed: next,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(color: color, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown until a licensed translation pack is installed. Never filled with
/// placeholder religious text.
class _TranslationSlot extends StatelessWidget {
  const _TranslationSlot({required this.palette});
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      padding: const EdgeInsets.all(NoorSpacing.md),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.translate_rounded, color: p.accentText, size: 20),
              const SizedBox(width: 8),
              Text(
                AppLocalizations.of(context).readerTranslationTitle,
                style: TextStyle(color: p.text, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(context).readerNoTranslation,
            style: TextStyle(color: p.muted, height: 1.5),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => context.push('/more/sources'),
              child: Text(
                AppLocalizations.of(context).readerViewSources,
                style: TextStyle(color: p.accentText),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _JumpDialog extends StatefulWidget {
  const _JumpDialog({required this.count});
  final int count;

  @override
  State<_JumpDialog> createState() => _JumpDialogState();
}

class _JumpDialogState extends State<_JumpDialog> {
  final _c = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final v = int.tryParse(_c.text.trim());
    if (v == null || v < 1 || v > widget.count) {
      setState(
        () =>
            _error = AppLocalizations.of(context)
                .readerEnterNumber(widget.count),
      );
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppLocalizations.of(context).readerGoToAyah),
      content: TextField(
        controller: _c,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          hintText: '1 – ${widget.count}',
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppLocalizations.of(context).readerCancel),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(AppLocalizations.of(context).readerGo),
        ),
      ],
    );
  }
}

class _SettingsSheet extends ConsumerWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(readerSettingsProvider);
    final n = ref.read(readerSettingsProvider.notifier);
    final indopakInstalled = ref
        .watch(indopakEditionInstalledProvider)
        .maybeWhen(data: (v) => v, orElse: () => false);
    final indopakFontInstalled = ref
        .watch(indopakFontInstalledProvider)
        .maybeWhen(data: (v) => v, orElse: () => false);
    final indopakTextSyncedAt = ref
        .watch(indopakTextSyncedAtProvider)
        .maybeWhen(data: (v) => v, orElse: () => null);
    final selectedEdition = indopakInstalled
        ? s.scriptEditionId
        : tanzilEditionId;

    Future<void> downloadIndopakFont() async {
      try {
        await IndopakFontDownloadService(
          database: ref.read(databaseProvider),
        ).downloadAndLoad();
        ref.invalidate(indopakFontInstalledProvider);
        ref.invalidate(indopakEditionInstalledProvider);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('IndoPak font downloaded and verified.'),
            ),
          );
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Font download failed. Please retry.')),
          );
        }
      }
    }

    Future<void> syncIndopakText() async {
      final config = await showDialog<({String url, String key})>(
        context: context,
        builder: (_) => const _IndopakGatewayDialog(),
      );
      if (config == null || !context.mounted) return;
      try {
        final count = await IndopakGatewaySyncService(
          database: ref.read(databaseProvider),
        ).syncAndInstall(
          gatewayUrl: config.url,
          gatewayKey: config.key,
        );
        ref.invalidate(indopakEditionInstalledProvider);
        ref.invalidate(indopakTextSyncedAtProvider);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Installed $count IndoPak Quran verses.')),
          );
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Quran text sync failed. Check the connection and retry.'),
            ),
          );
        }
      }
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          NoorSpacing.md,
          NoorSpacing.xs,
          NoorSpacing.md,
          NoorSpacing.md,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.readerReadingMode,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: NoorSpacing.xs),
              SegmentedButton<ReadingMode>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: ReadingMode.continuous,
                    icon: const Icon(Icons.view_agenda_outlined),
                    label: Text(l.readerContinuous),
                  ),
                  ButtonSegment(
                    value: ReadingMode.ayahByAyah,
                    icon: const Icon(Icons.view_carousel_outlined),
                    label: Text(l.readerAyahByAyah),
                  ),
                ],
                selected: {s.mode},
                onSelectionChanged: (values) {
                  if (values.isNotEmpty) n.setMode(values.first);
                },
              ),
              const Divider(height: NoorSpacing.xl),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                initiallyExpanded: true,
                title: Text(l.readerTranslationTafseer),
                children: const [
                  TranslationToggles(),
                  SizedBox(height: NoorSpacing.sm),
                  TafseerToggles(),
                ],
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: Text(l.readerTextAppearance),
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: selectedEdition,
                    decoration: const InputDecoration(
                      labelText: 'Quran script',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: tanzilEditionId,
                        child: Text('Uthmani'),
                      ),
                      DropdownMenuItem(
                        value: qfIndopakEditionId,
                        enabled: indopakInstalled,
                        child: Text(
                          indopakInstalled
                              ? 'IndoPak Nastaleeq'
                              : 'IndoPak Nastaleeq · download required',
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) n.setScriptEdition(value);
                    },
                  ),
                  if (!indopakFontInstalled)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: downloadIndopakFont,
                        icon: const Icon(Icons.download_rounded),
                        label: const Text(
                          'Download IndoPak font for offline use',
                        ),
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(top: NoorSpacing.xs),
                      child: Text(qfFontCredit),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: syncIndopakText,
                      icon: const Icon(Icons.sync_rounded),
                      label: Text(
                        indopakInstalled
                            ? 'Refresh IndoPak Quran text'
                            : 'Download IndoPak Quran text',
                      ),
                    ),
                  ),
                  if (indopakTextSyncedAt != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: NoorSpacing.sm),
                      child: Text(
                        'Last Content Sync: ${indopakTextSyncedAt.toLocal()}',
                      ),
                    ),
                  const Text(
                    'Refresh at least every 7 days when internet is available. '
                    'Installed Quran text remains readable offline.',
                  ),
                  const SizedBox(height: NoorSpacing.md),
                  DropdownButtonFormField<UrduReaderFont>(
                    value: s.urduFont,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Urdu translation font',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: UrduReaderFont.nastaliq,
                        child: Text('Nastaliq'),
                      ),
                      DropdownMenuItem(
                        value: UrduReaderFont.naskh,
                        child: Text('Naskh'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) n.setUrduFont(value);
                    },
                  ),
                  DropdownButtonFormField<EnglishReaderFont>(
                    value: s.englishFont,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'English translation font',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: EnglishReaderFont.manrope,
                        child: Text('Manrope'),
                      ),
                      DropdownMenuItem(
                        value: EnglishReaderFont.system,
                        child: Text('System default'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) n.setEnglishFont(value);
                    },
                  ),
                  const SizedBox(height: NoorSpacing.sm),
                  Text(l.readerArabicSize(s.arabicSize.round())),
                  Slider(
                    value: s.arabicSize,
                    min: ReaderSettings.minArabicSize,
                    max: ReaderSettings.maxArabicSize,
                    onChanged: n.setArabicSize,
                  ),
                  Text(l.readerLineHeight(s.lineHeight.toStringAsFixed(1))),
                  Slider(
                    value: s.lineHeight,
                    min: ReaderSettings.minLineHeight,
                    max: ReaderSettings.maxLineHeight,
                    onChanged: n.setLineHeight,
                  ),
                ],
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: Text(l.readerAudioHighlighting),
                children: [
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Word-by-word audio highlighting'),
                    value: s.wordHighlightEnabled,
                    onChanged: n.setWordHighlightEnabled,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IndopakGatewayDialog extends StatefulWidget {
  const _IndopakGatewayDialog();

  @override
  State<_IndopakGatewayDialog> createState() => _IndopakGatewayDialogState();
}

class _IndopakGatewayDialogState extends State<_IndopakGatewayDialog> {
  final _url = TextEditingController();
  final _key = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    super.dispose();
  }

  void _submit() {
    final url = _url.text.trim();
    final key = _key.text.trim();
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      setState(() => _error = 'Enter a valid HTTPS gateway address.');
      return;
    }
    if (key.length < 32) {
      setState(() => _error = 'Enter the gateway key from your private server configuration.');
      return;
    }
    Navigator.pop(context, (url: url, key: key));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Connect Quran Sync Gateway'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _url,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Gateway HTTPS address',
                hintText: 'https://quran-sync.example.com',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _key,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                labelText: 'Gateway access key',
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 8),
            const Text(
              'This is your self-hosted gateway key, not your Quran Foundation Client Secret. Never enter the Client Secret here.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Connect and download'),
        ),
      ],
    );
  }
}

class _Credit extends StatelessWidget {
  const _Credit({required this.text, required this.palette});
  final String text;
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: TextStyle(color: p.muted, height: 1.5)),
          const SizedBox(height: 6),
          SelectableText(
            'https://tanzil.net',
            style: TextStyle(color: p.accentText),
          ),
        ],
      ),
    );
  }
}
