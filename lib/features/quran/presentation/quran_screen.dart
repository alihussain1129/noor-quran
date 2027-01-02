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
import '../audio/quran_mini_player.dart';
import '../data/quran_providers.dart';
import '../data/reading_position.dart';
import '../data/surah_favourites.dart';
import '../data/surah_meta_data.dart';
import '../data/surah_meta_model.dart';
import '../data/surah_search.dart';
import 'quran_library_screen.dart';
import 'quran_text_style.dart';

enum _Filter { all, makki, madani, favourites }

class QuranScreen extends ConsumerStatefulWidget {
  const QuranScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends ConsumerState<QuranScreen> {
  _Filter _filter = _Filter.all;
  bool _alphabetical = false;
  String _query = '';

  List<SurahMeta> _visible(Set<int> favs) {
    final query = foldLatin(_query.trim());
    final list = surahMetaData
        .where((s) => query.isEmpty ||
            foldLatin('${s.transliteration} ${s.english}').contains(query) ||
            s.arabic.contains(_query.trim()))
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
        initialIndex: widget.initialTab.clamp(0, 2).toInt(),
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
                Tab(icon: Icon(Icons.library_books_outlined), text: 'My Library'),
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
              tooltip: 'Quran Settings',
              icon: Icon(Icons.settings_outlined, color: p.accentText),
              onPressed: () => context.push('/quran/settings'),
            ),
            PopupMenuButton<String>(
              tooltip: 'More Quran sections',
              icon: Icon(Icons.more_vert_rounded, color: p.accentText),
              onSelected: (value) {
                switch (value) {
                  case 'tafseer':
                    context.push('/quran/tafseer-home');
                  case 'downloads':
                    context.push('/quran/downloads');
                  case 'tafseer-search':
                    context.push('/quran/tafseer-search');
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'tafseer', child: Text('Tafseer')),
                PopupMenuItem(value: 'downloads', child: Text('Downloads')),
                PopupMenuItem(value: 'tafseer-search', child: Text('Search Tafseer')),
              ],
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
                if (lastValid) _ContinueCard(position: last, palette: p),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('Browse Surahs',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: p.text, fontWeight: FontWeight.w800)),
                      ),
                      Text('114 Surahs',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: p.muted)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Search Surah…',
                      prefixIcon: const Icon(Icons.search_rounded),
                      isDense: true,
                      filled: true,
                      fillColor: p.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: p.line),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: p.line),
                      ),
                    ),
                  ),
                ),
                _FilterBar(
                  palette: p,
                  filter: _filter,
                  alphabetical: _alphabetical,
                  onFilter: (f) => setState(() => _filter = f),
                  onToggleSort: () =>
                      setState(() => _alphabetical = !_alphabetical),
                ),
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
            const QuranLibraryScreen(),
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
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: .55),
                borderRadius: BorderRadius.circular(18),
              ),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                labelColor: colors.onPrimary,
                unselectedLabelColor: colors.onSurfaceVariant,
                tabs: const [
                  Tab(icon: Icon(Icons.headphones_rounded), text: 'Recitations'),
                  Tab(icon: Icon(Icons.mosque_rounded), text: 'Taraweeh'),
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                      child: Material(
                        color: colors.primaryContainer.withValues(alpha: .55),
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => showQuranAudioSheet(
                            context,
                            surah: 1,
                            ayah: 1,
                            onPlaybackStarted: (number, ayah) {
                              if (context.mounted) {
                                context.push('/quran/surah/$number?ayah=$ayah');
                              }
                            },
                            onTaraweehPlaybackStarted: (number, start, end, episodeId) {
                              if (context.mounted) {
                                context.push('/quran/surah/$number?ayah=$start&passageStart=$start&passageEnd=$end&episode=${Uri.encodeQueryComponent(episodeId)}');
                              }
                            },
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Icon(Icons.person_rounded, color: colors.primary, size: 28),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Choose reciter', style: TextStyle(fontWeight: FontWeight.w800)),
                                      SizedBox(height: 3),
                                      Text('Select a reciter and manage playback options.'),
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
                      padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
                      child: Row(
                        children: [
                          Text('SURAH RECITATIONS',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: colors.primary, letterSpacing: .8, fontWeight: FontWeight.w800)),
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
                          return Card(
                            margin: EdgeInsets.zero,
                            elevation: 0,
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: colors.primaryContainer,
                                foregroundColor: colors.primary,
                                child: Text('${surah.number}'),
                              ),
                              title: Text(surah.transliteration,
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text('${surah.english} · ${surah.ayahs} Ayahs'),
                              trailing: Icon(Icons.play_circle_fill_rounded,
                                color: colors.primary, size: 28),
                              onTap: () => showQuranAudioSheet(
                                context,
                                surah: surah.number,
                                ayah: 1,
                                onPlaybackStarted: (number, ayah) {
                                  if (context.mounted) {
                                    final route = QuranAudioController.instance.isExternalPlayback
                                        ? '/quran/surah/$number?ayah=$ayah'
                                        : '/quran/surah/$number?ayah=$ayah';
                                    context.push(route);
                                  }
                                },
                                onTaraweehPlaybackStarted: (number, start, end, episodeId) {
                                  if (context.mounted) {
                                    context.push('/quran/surah/$number?ayah=$start&passageStart=$start&passageEnd=$end&episode=${Uri.encodeQueryComponent(episodeId)}');
                                  }
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const SizedBox(height: 20),
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Icon(Icons.mosque_rounded, color: colors.primary, size: 42),
                      ),
                      const SizedBox(height: 18),
                      Text('Taraweeh recordings',
                        style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      Text(
                        'Browse saved Taraweeh recitations, select a passage and follow the Ayah highlighting in the Quran reader.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant, height: 1.45),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => showLuhaidanJamaatSheet(
                            context,
                            onPlaybackStarted: (number, start, end, episodeId) {
                              if (context.mounted) {
                                context.push('/quran/surah/$number?ayah=$start&passageStart=$start&passageEnd=$end&episode=${Uri.encodeQueryComponent(episodeId)}');
                              }
                            },
                          ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Open Taraweeh recordings'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const QuranMiniPlayer(),
        ],
      ),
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
    final radius = BorderRadius.circular(22);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Material(
        color: NoorColors.deepGreen,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: radius,
          onTap: () => context.push(
            '/quran/surah/${position.surah}?ayah=${position.ayah}',
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 78,
                  height: 88,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.accent.withValues(alpha: .65)),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(Icons.auto_awesome_outlined,
                        color: p.accent.withValues(alpha: .5), size: 58),
                      Icon(Icons.menu_book_rounded, color: Colors.white, size: 39),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context).quranContinueReading,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        meta.transliteration,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Ayah ${position.ayah} of ${meta.ayahs}',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.play_arrow_rounded, color: NoorColors.deepGreen, size: 18),
                            const SizedBox(width: 4),
                            Text('Continue',
                              style: TextStyle(
                                color: NoorColors.deepGreen,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              )),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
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
