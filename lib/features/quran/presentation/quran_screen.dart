import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_colors.dart';
import '../../../app/theme/noor_reader_palette.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/noor_backdrop.dart';
import '../audio/quran_audio_sheet.dart';
import '../audio/luhaidan_jamaat_sheet.dart';
import '../audio/quran_audio_controller.dart';
import '../data/quran_providers.dart';
import '../data/reading_position.dart';
import '../data/surah_favourites.dart';
import '../data/surah_meta_data.dart';
import '../data/surah_meta_model.dart';
import '../data/surah_search.dart';
import 'quran_downloads_screen.dart';
import 'quran_text_style.dart';

enum _Filter { all, makki, madani, favourites }

class QuranScreen extends ConsumerStatefulWidget {
  const QuranScreen({super.key});

  @override
  ConsumerState<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends ConsumerState<QuranScreen> {
  _Filter _filter = _Filter.all;
  bool _alphabetical = false;

  List<SurahMeta> _visible(Set<int> favs) {
    final list = surahMetaData
        .where(
          (s) => switch (_filter) {
            _Filter.all => true,
            _Filter.makki => !s.medinan,
            _Filter.madani => s.medinan,
            _Filter.favourites => favs.contains(s.number),
          },
        )
        .toList();
    if (_alphabetical) {
      list.sort(
        (a, b) =>
            foldLatin(a.transliteration)
                .compareTo(foldLatin(b.transliteration)),
      );
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = NoorReaderPalette.of(context);
    final installed = ref.watch(surahListProvider);
    final last = ref.watch(lastReadProvider);
    final favs = ref.watch(favouriteSurahsProvider);

    return NoorBackdrop(
      palette: p,
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            l.quranReaderTitle,
            style: TextStyle(color: p.text, fontWeight: FontWeight.w700),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(58),
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.center,
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorPadding: const EdgeInsets.fromLTRB(0, 5, 0, 5),
              indicator: BoxDecoration(
                color: p.accent.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(15),
              ),
              labelColor: p.accentText,
              unselectedLabelColor: p.muted,
              labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              tabs: [
                Tab(icon: Icon(Icons.menu_book_outlined), text: 'Read'),
                Tab(icon: Icon(Icons.headphones_outlined), text: 'Listen'),
                Tab(icon: Icon(Icons.library_books_outlined), text: 'Library'),
              ],
            ),
          ),
          actions: [
            IconButton(
              tooltip: AppLocalizations.of(context).quranSearch,
              icon: Icon(Icons.manage_search_rounded, color: p.accentText),
              onPressed: () => context.push('/quran/search'),
            ),
            IconButton(
              tooltip: AppLocalizations.of(context).itemBookmarks,
              icon: Icon(Icons.bookmarks_outlined, color: p.accentText),
              onPressed: () => context.push('/quran/bookmarks'),
            ),
            IconButton(
              tooltip: 'Quran preferences',
              icon: Icon(Icons.tune_rounded, color: p.accentText),
              onPressed: () => context.push('/quran/settings'),
            ),
          ],
        ),
        body: TabBarView(
          children: [
            installed.when(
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
                    onPressed: () => ref.invalidate(surahListProvider),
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
            final visible = _visible(favs);
            final lastValid =
                last != null && last.surah >= 1 && last.surah <= 114;
            return Column(
              children: [
                _FilterBar(
                  palette: p,
                  filter: _filter,
                  alphabetical: _alphabetical,
                  onFilter: (f) => setState(() => _filter = f),
                  onToggleSort: () =>
                      setState(() => _alphabetical = !_alphabetical),
                ),
                if (lastValid) _ContinueCard(position: last, palette: p),
                Expanded(
                  child: visible.isEmpty
                      ? _EmptyState(
                          palette: p,
                          message:
                              _filter == _Filter.favourites
                              ? AppLocalizations.of(context).quranNoFavourites
                              : AppLocalizations.of(context).quranNoSurahMatch,
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(
                            NoorSpacing.md,
                            NoorSpacing.xs,
                            NoorSpacing.md,
                            NoorSpacing.lg,
                          ),
                          itemCount: visible.length,
                          itemBuilder: (context, i) {
                            final s = visible[i];
                            return _SurahRow(
                              meta: s,
                              palette: p,
                              ayahsWord: l.versesWord,
                              lastAyah: lastValid && last.surah == s.number
                                  ? last.ayah
                                  : null,
                              favourite: favs.contains(s.number),
                              onTap: () =>
                                  context.push('/quran/surah/${s.number}'),
                              onToggleFavourite: () => unawaited(
                                ref
                                    .read(favouriteSurahsProvider.notifier)
                                    .toggle(s.number),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
            ),
            const _QuranAudioLibraryTab(),
            const QuranDownloadsScreen(),
          ],
        ),
      ),
      ),
    );
  }
}

class _QuranAudioLibraryTab extends StatelessWidget {
  const _QuranAudioLibraryTab();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Material(
            color: colors.primaryContainer.withValues(alpha: .62),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => showLuhaidanJamaatSheet(
                context,
                onPlaybackStarted: (number, ayah) {
                  if (context.mounted) {
                    context.push('/quran/surah/$number?ayah=$ayah');
                  }
                },
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.mosque_rounded, color: colors.primary, size: 25),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Taraweeh recordings',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.onSurface, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 3),
                          Text('Listen to saved recitations and follow the selected passage.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant, height: 1.35)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: colors.primary),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [colors.primary, colors.primary.withValues(alpha: .82)],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: colors.onPrimary.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(Icons.headphones_rounded, size: 26, color: colors.onPrimary),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Listen to the Quran',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onPrimary, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text('Choose a Surah, follow each Ayah and save recitations for offline listening.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onPrimary.withValues(alpha: .84), height: 1.4)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
          child: Row(
            children: [
              Text('CHOOSE A SURAH',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.primary, letterSpacing: 1.05, fontWeight: FontWeight.w800)),
              const Spacer(),
              Text('114 Surahs',
                style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
            itemCount: surahMetaData.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final surah = surahMetaData[index];
              return Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: colors.outlineVariant.withValues(alpha: .55)),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(17),
                  onTap: () => showQuranAudioSheet(
                    context,
                    surah: surah.number,
                    ayah: 1,
                    onPlaybackStarted: (number, ayah) {
                      if (context.mounted) {
                        final route = QuranAudioController.instance.isExternalPlayback
                            ? '/quran/surah/$number?ayah=$ayah'
                            : '/quran/audio/surah/$number?ayah=$ayah';
                        context.push(route);
                      }
                    },
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.primaryContainer.withValues(alpha: .7),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Text('${surah.number}',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: colors.primary, fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(surah.transliteration,
                                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 3),
                              Text('${surah.english} · ${surah.ayahs} Ayahs',
                                style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(surah.arabic,
                          textDirection: TextDirection.rtl,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w600, color: colors.primary)),
                        const SizedBox(width: 9),
                        Icon(Icons.play_circle_filled_rounded, color: colors.primary, size: 26),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.palette,
    required this.filter,
    required this.alphabetical,
    required this.onFilter,
    required this.onToggleSort,
  });
  final NoorReaderPalette palette;
  final _Filter filter;
  final bool alphabetical;
  final ValueChanged<_Filter> onFilter;
  final VoidCallback onToggleSort;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md),
        children: [
          _Chip(
            palette: p,
            label: AppLocalizations.of(context).quranFilterAll,
            selected: filter == _Filter.all,
            onTap: () => onFilter(_Filter.all),
          ),
          const SizedBox(width: 8),
          _Chip(
            palette: p,
            label: AppLocalizations.of(context).typeMakki,
            selected: filter == _Filter.makki,
            onTap: () => onFilter(_Filter.makki),
          ),
          const SizedBox(width: 8),
          _Chip(
            palette: p,
            label: AppLocalizations.of(context).typeMadani,
            selected: filter == _Filter.madani,
            onTap: () => onFilter(_Filter.madani),
          ),
          const SizedBox(width: 8),
          _Chip(
            palette: p,
            icon: Icons.star_rounded,
            semantics: AppLocalizations.of(context).quranFavouriteSurahs,
            selected: filter == _Filter.favourites,
            onTap: () => onFilter(_Filter.favourites),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: alphabetical
                ? AppLocalizations.of(context).quranSortedAz
                : AppLocalizations.of(context).quranMushafOrder,
            icon: Icon(
              alphabetical
                  ? Icons.sort_by_alpha_rounded
                  : Icons.format_list_numbered_rounded,
              color: p.accentText,
            ),
            onPressed: onToggleSort,
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.palette,
    required this.selected,
    required this.onTap,
    this.label,
    this.icon,
    this.semantics,
  });
  final NoorReaderPalette palette;
  final bool selected;
  final VoidCallback onTap;
  final String? label;
  final IconData? icon;
  final String? semantics;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final radius = BorderRadius.circular(26);
    final fg = selected ? NoorColors.deepGreen : p.text;
    return Semantics(
      button: true,
      selected: selected,
      label: semantics ?? label,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: NoorMotion.fast,
        curve: NoorMotion.curve,
        decoration: BoxDecoration(
          color: selected ? p.accent : Colors.transparent,
          borderRadius: radius,
          border: Border.all(color: selected ? p.accent : p.line),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Center(
                  child: icon != null
                      ? Icon(icon, size: 22, color: fg)
                      : Text(
                          label ?? '',
                          style: TextStyle(
                            color: fg,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.position, required this.palette});
  final ReadingPosition position;
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final meta = surahMetaData[position.surah - 1];
    final radius = BorderRadius.circular(NoorRadius.chip + 4);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NoorSpacing.md,
        NoorSpacing.xs,
        NoorSpacing.md,
        NoorSpacing.sm,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: radius,
          border: Border.all(color: p.accent.withValues(alpha: 0.6)),
          boxShadow: NoorShadows.soft(Theme.of(context).brightness),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: radius,
            onTap: () => context.push(
              '/quran/surah/${position.surah}?ayah=${position.ayah}',
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NoorSpacing.md,
                vertical: 12,
              ),
              child: Row(
                children: [
                  Icon(Icons.menu_book_rounded, color: p.accentText, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLocalizations.of(context).quranContinueReading,
                          style: TextStyle(
                            color: p.text,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppLocalizations.of(context).quranContinueSubtitle(
                            meta.transliteration,
                            position.ayah,
                          ),
                          style: TextStyle(color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: p.accentText),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SurahRow extends StatelessWidget {
  const _SurahRow({
    required this.meta,
    required this.palette,
    required this.ayahsWord,
    required this.lastAyah,
    required this.favourite,
    required this.onTap,
    required this.onToggleFavourite,
  });
  final SurahMeta meta;
  final NoorReaderPalette palette;
  final String ayahsWord;
  final int? lastAyah;
  final bool favourite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavourite;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final isLast = lastAyah != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isLast ? p.accent.withValues(alpha: 0.14) : p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: p.accent.withValues(alpha: isLast ? 0.7 : 0.35),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.surface,
                  border: Border.all(color: p.accent, width: 1.4),
                ),
                child: Text(
                  '${meta.number}',
                  style: TextStyle(
                    color: p.accentText,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        meta.arabic,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: uthmaniFontFamily,
                          fontFamilyFallback: const <String>[],
                          fontSize: 22,
                          height: 1.6,
                          color: p.text,
                        ),
                      ),
                    ),
                    Text(
                      '${meta.transliteration} · ${meta.english}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.muted, fontSize: 13),
                    ),
                    if (isLast)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          AppLocalizations.of(context).quranLastRead(lastAyah!),
                          style: TextStyle(
                            color: p.accentText,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${meta.ayahs} $ayahsWord',
                    style: TextStyle(color: p.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  _TypePill(medinan: meta.medinan, palette: p),
                ],
              ),
              IconButton(
                tooltip: favourite
                    ? AppLocalizations.of(context).quranRemoveFavourite
                    : AppLocalizations.of(context).quranAddFavourite,
                icon: Icon(
                  favourite ? Icons.star_rounded : Icons.star_border_rounded,
                  color: favourite ? p.accent : p.muted,
                ),
                onPressed: onToggleFavourite,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypePill extends StatelessWidget {
  const _TypePill({required this.medinan, required this.palette});
  final bool medinan;
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: medinan ? p.madaniBg : p.makkiBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        medinan
            ? AppLocalizations.of(context).typeMadani
            : AppLocalizations.of(context).typeMakki,
        style: TextStyle(
          color: medinan ? p.madaniFg : p.makkiFg,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.palette, required this.message});
  final NoorReaderPalette palette;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(NoorSpacing.lg),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.muted, height: 1.5),
        ),
      ),
    );
  }
}
