import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_colors.dart';
import '../../wallpaper_studio/data/hadith_layer.dart' show hadithArabicFont;
import '../data/hadeeth_providers.dart' show hadeethCollectionKey;
import '../data/hadeeth_store.dart';
import '../data/hadith_store.dart';
import '../data/hadith_user_state.dart';
import 'hadeeth_bookmarks_screen.dart';
import 'hadeeth_list_screen.dart';
import 'hadeeth_reader_screen.dart';
import 'hadith_home_screen.dart';

const _sourceKeys = <(String, String)>[
  ('Collection', 'collection'),
  ('Source', 'source'),
  ('Source link', 'sourceUrl'),
  ('Terms', 'terms'),
  ('Built', 'builtAtUtc'),
  ('Imported records', 'imported'),
  ('Data checksum', 'rawSha256'),
];

/// Desired collections. None is installed: they are shown as unavailable and
/// carry no counts.
const _desired = <(String, String)>[
  ('صحيح البخاري', 'Sahih al-Bukhari'),
  ('صحيح مسلم', 'Sahih Muslim'),
  ('سنن أبي داود', 'Sunan Abi Dawood'),
  ('جامع الترمذي', "Jami' at-Tirmidhi"),
  ('سنن النسائي', "Sunan an-Nasa'i"),
  ('سنن ابن ماجه', 'Sunan Ibn Majah'),
];

const _filters = <(String?, String)>[
  (null, 'All'),
  ('sahih', 'Sahih'),
  ('hasan', 'Hasan'),
  ('daif', 'Daif'),
  ('fav', 'Favourites'),
];

const _pageSize = 30;

class _Data {
  const _Data(this.count, this.categories, this.daily, this.last);
  final int count;
  final List<HadeethCategory> categories;
  final HadeethRecord? daily;
  final HadeethRecord? last;
}

class HadeethHomeScreen extends StatefulWidget {
  const HadeethHomeScreen({super.key, required this.store, this.bukhari});
  final HadeethStore store;

  /// Sahih al-Bukhari database, or null when it is not installed.
  final HadithStore? bukhari;

  @override
  State<HadeethHomeScreen> createState() => _HadeethHomeScreenState();
}

class _HadeethHomeScreenState extends State<HadeethHomeScreen> {
  /// Bukhari counts as installed only when its file is valid and its terms
  /// are confirmed in the file itself. Nothing is assumed here.
  bool _bukhariReady(String english) =>
      english == 'Sahih al-Bukhari' &&
      widget.bukhari != null &&
      widget.bukhari!.termsConfirmed;

  String _lang = 'ur';
  String? _filter;
  List<HadeethListItem> _items = const [];
  bool _hasMore = false;
  bool _busyList = false;
  bool _listError = false;
  late Future<_Data> _data = _load();

  @override
  void initState() {
    super.initState();
    unawaited(_restoreLang());
  }

  Future<void> _restoreLang() async {
    try {
      final p = await SharedPreferences.getInstance();
      final l = p.getString(hadeethLangPrefKey);
      if (l != null && (l == 'ar' || l == 'ur' || l == 'en') && mounted) {
        setState(() => _lang = l);
      }
    } catch (_) {}
  }

  String _preview(HadeethRecord r) =>
      r.text(_lang)?.title ?? r.ar?.title ?? 'Hadith ${r.id}';

  Future<_Data> _load() async {
    final s = widget.store;
    final id = await s.dailyId(DateTime.now());
    HadeethRecord? last;
    try {
      final u = await HadithUserState.open(hadeethCollectionKey);
      final lid = u.lastRead;
      if (lid != null) last = await s.byId(lid);
    } catch (_) {
      // Continue reading is optional.
    }
    return _Data(
      await s.count(),
      await s.categories(),
      id == null ? null : await s.byId(id),
      last,
    );
  }

  void _select(String? f) {
    setState(() {
      _filter = f;
      _items = const [];
      _hasMore = false;
      _listError = false;
    });
    if (f != null) unawaited(_loadList());
  }

  Future<void> _loadList() async {
    final f = _filter;
    if (f == null) return;
    setState(() => _busyList = true);
    try {
      var got = <HadeethListItem>[];
      var more = false;
      if (f == 'fav') {
        final u = await HadithUserState.open(hadeethCollectionKey);
        for (final id in u.bookmarks) {
          final r = await widget.store.byId(id);
          if (r != null) {
            got.add(HadeethListItem(id: r.id, title: _preview(r)));
          }
        }
      } else {
        got = await widget.store.pageByGrade(
          hadeethGradeBuckets[f]!,
          lang: _lang,
          limit: _pageSize,
          offset: _items.length,
        );
        more = got.length == _pageSize;
      }
      if (!mounted || _filter != f) return;
      setState(() {
        _items = f == 'fav' ? got : [..._items, ...got];
        _hasMore = more;
        _busyList = false;
        _listError = false;
      });
    } catch (_) {
      if (!mounted || _filter != f) return;
      setState(() {
        _busyList = false;
        _listError = true;
      });
    }
  }

  void _push(Widget w) {
    unawaited(
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => w))
          .then((_) {
            if (!mounted) return;
            setState(() {
              _data = _load();
              if (_filter == 'fav') _items = const [];
            });
            unawaited(_restoreLang());
            if (_filter == 'fav') unawaited(_loadList());
          }),
    );
  }

  void _openReader(String id) =>
      _push(HadeethReaderScreen(store: widget.store, id: id, lang: _lang));

  Widget _note(String text, {bool retry = false}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(NoorSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (retry)
            TextButton.icon(
              onPressed: () => setState(() {
                _data = _load();
              }),
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Retry'),
            ),
        ],
      ),
    ),
  );

  Widget _searchField() {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(28),
      onTap: () => _push(
        HadeethListScreen(
          store: widget.store,
          title: 'Search',
          lang: _lang,
          search: true,
        ),
      ),
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color ?? cs.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: cs.outline),
        ),
        child: Row(
          children: [
            Icon(Icons.search_rounded, color: cs.onSurfaceVariant),
            const SizedBox(width: NoorSpacing.sm),
            Expanded(
              child: Text(
                'Search Hadith in Arabic, Urdu or English...',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chips() {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (key, label) in _filters)
            Padding(
              padding: const EdgeInsets.only(right: NoorSpacing.sm),
              child: ChoiceChip(
                showCheckmark: false,
                avatar: key == 'fav'
                    ? Icon(
                        Icons.star_rounded,
                        size: 18,
                        color: _filter == key ? cs.onPrimary : cs.secondary,
                      )
                    : null,
                label: Text(label),
                selected: _filter == key,
                selectedColor: cs.primary,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: _filter == key ? cs.onPrimary : cs.onSurface,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(NoorRadius.chip + 6),
                  side: BorderSide(color: cs.outline),
                ),
                onSelected: (_) => _select(key),
              ),
            ),
        ],
      ),
    );
  }

  Widget _continueCard(HadeethRecord last) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(NoorRadius.card),
        onTap: () => _openReader(last.id),
        child: Padding(
          padding: const EdgeInsets.all(NoorSpacing.md),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: cs.primary.withValues(alpha: 0.12),
                child: Icon(Icons.menu_book_rounded, color: cs.primary),
              ),
              const SizedBox(width: NoorSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Continue reading',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        color: cs.primary,
                      ),
                    ),
                    Text(
                      widget.store.collection.isEmpty
                          ? 'HadeethEnc'
                          : widget.store.collection,
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                    Text(
                      _preview(last),
                      textDirection: dirFor(_lang),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: cs.primary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dailyCard(HadeethRecord daily) => Card(
    child: ListTile(
      leading: const Icon(Icons.wb_sunny_outlined),
      title: const Text('Hadith of the day'),
      subtitle: Text(
        _preview(daily),
        textDirection: dirFor(_lang),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: () => _openReader(daily.id),
    ),
  );

  List<Widget> _filtered() {
    final f = _filter!;
    final cs = Theme.of(context).colorScheme;
    final dir = dirFor(_lang);
    return [
      const SizedBox(height: NoorSpacing.md),
      if (f != 'fav')
        Padding(
          padding: const EdgeInsets.only(bottom: NoorSpacing.sm),
          child: Text(
            'Shows hadith whose grade is exactly this word in the source. '
            'Qualified grades appear under All only.',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
        ),
      if (_listError)
        _note('Could not load this list.', retry: false)
      else if (!_busyList && _items.isEmpty)
        _note(
          f == 'fav'
              ? 'No bookmarks yet.'
              : 'No hadith in the installed data has exactly this grade.',
        ),
      for (final it in _items)
        Card(
          margin: const EdgeInsets.only(bottom: NoorSpacing.sm),
          child: ListTile(
            title: Text(
              it.title ?? 'Hadith ${it.id}',
              textDirection: dir,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _openReader(it.id),
          ),
        ),
      if (_busyList)
        const Padding(
          padding: EdgeInsets.all(NoorSpacing.md),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_hasMore)
        TextButton(
          onPressed: () => unawaited(_loadList()),
          child: const Text('Load more'),
        ),
    ];
  }

  List<Widget> _collections(_Data d) {
    final s = widget.store;
    final cs = Theme.of(context).colorScheme;
    return [
      const SizedBox(height: NoorSpacing.md),
      Row(
        children: [
          Expanded(
            child: Text(
              'Hadith Collections',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 20,
                color: cs.primary,
              ),
            ),
          ),
          Text(
            '${_bukhariReady('Sahih al-Bukhari') ? 2 : 1} of ${_desired.length + 1} installed',
            style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      const SizedBox(height: NoorSpacing.sm),
      _CollectionCard(
        english: s.collection.isEmpty ? 'HadeethEnc' : s.collection,
        blurb: 'Arabic, Urdu and English text',
        count: d.count,
        sections: d.categories.length,
        onTap: () => _push(
          _SectionsScreen(store: s, lang: _lang, categories: d.categories),
        ),
      ),
      for (final (ar, en) in _desired)
        _CollectionCard(
          english: en,
          arabic: ar,
          blurb: _bukhariReady(en)
              ? 'Arabic text'
              : 'Collection data not installed',
          count: _bukhariReady(en) ? widget.bukhari!.importedCount : null,
          onTap: _bukhariReady(en)
              ? () => _push(HadithHomeScreen(store: widget.bukhari!))
              : null,
        ),
      const SizedBox(height: NoorSpacing.sm),
      ExpansionTile(
        title: const Text('Source and licence'),
        children: [
          for (final (label, key) in _sourceKeys)
            if ((s.meta[key] ?? '').isNotEmpty)
              ListTile(
                dense: true,
                title: Text(label),
                subtitle: SelectableText(s.meta[key]!),
              ),
        ],
      ),
    ];
  }

  Widget _body(_Data d) {
    final last = d.last;
    final daily = d.daily;
    return ListView(
      padding: const EdgeInsets.all(NoorSpacing.md),
      children: [
        _searchField(),
        const SizedBox(height: NoorSpacing.md),
        _chips(),
        if (_filter != null)
          ..._filtered()
        else ...[
          const SizedBox(height: NoorSpacing.md),
          if (last != null) _continueCard(last),
          if (last != null) const SizedBox(height: NoorSpacing.sm),
          if (daily != null) _dailyCard(daily),
          ..._collections(d),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: NoorColors.deepGreen,
        foregroundColor: NoorColors.ivory,
        toolbarHeight: 84,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Hadith',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
            ),
            Text(
              'Sayings of the Prophet ﷺ',
              style: TextStyle(
                fontSize: 13,
                color: NoorColors.ivory.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
        actions: [
          if (s.termsConfirmed)
            IconButton(
              tooltip: 'Search',
              icon: const Icon(Icons.search_rounded),
              onPressed: () => _push(
                HadeethListScreen(
                  store: s,
                  title: 'Search',
                  lang: _lang,
                  search: true,
                ),
              ),
            ),
          if (s.termsConfirmed)
            IconButton(
              tooltip: 'Bookmarks',
              icon: const Icon(Icons.bookmark_outline_rounded),
              onPressed: () =>
                  _push(HadeethBookmarksScreen(store: s, lang: _lang)),
            ),
        ],
      ),
      body: !s.termsConfirmed
          ? _note(
              'A hadith file is installed, but its licence is not cleared in '
              'the registry, so no hadith is shown.',
            )
          : FutureBuilder<_Data>(
              future: _data,
              builder: (context, snap) {
                if (snap.hasError) {
                  return _note(
                    'Could not open the hadith library.',
                    retry: true,
                  );
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                return _body(snap.data!);
              },
            ),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard({
    required this.english,
    required this.blurb,
    this.arabic,
    this.count,
    this.sections,
    this.onTap,
  });

  final String english;
  final String blurb;
  final String? arabic;
  final int? count;
  final int? sections;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final on = onTap != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: NoorSpacing.sm),
      child: Opacity(
        opacity: on ? 1 : 0.62,
        child: Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: cs.outline.withValues(alpha: 0.6)),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(NoorSpacing.md),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: NoorColors.deepGreen,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: cs.secondary.withValues(alpha: 0.7),
                      ),
                    ),
                    child: arabic == null
                        ? Icon(Icons.menu_book_rounded, color: cs.secondary)
                        : Text(
                            arabic!,
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: hadithArabicFont,
                              color: cs.secondary,
                              fontSize: 14,
                              height: 1.4,
                            ),
                          ),
                  ),
                  const SizedBox(width: NoorSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          english,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          blurb,
                          style: TextStyle(
                            fontSize: 13,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: NoorSpacing.sm),
                  if (on) ...[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$sections sections',
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          '$count',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                            color: cs.primary,
                          ),
                        ),
                        Text(
                          'Hadiths',
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    Icon(Icons.chevron_right_rounded, color: cs.primary),
                  ] else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(NoorRadius.chip),
                        border: Border.all(color: cs.outline),
                      ),
                      child: Text(
                        'Not installed',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionsScreen extends StatelessWidget {
  const _SectionsScreen({
    required this.store,
    required this.lang,
    required this.categories,
  });

  final HadeethStore store;
  final String lang;
  final List<HadeethCategory> categories;

  @override
  Widget build(BuildContext context) {
    final dir = dirFor(lang);
    return Scaffold(
      appBar: AppBar(
        title: Text(store.collection.isEmpty ? 'HadeethEnc' : store.collection),
      ),
      body: ListView(
        children: [
          for (final c in categories)
            ListTile(
              title: Text(categoryTitle(c, lang), textDirection: dir),
              trailing: c.count == null ? null : Text('${c.count}'),
              onTap: () => unawaited(
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => HadeethListScreen(
                      store: store,
                      title: categoryTitle(c, lang),
                      lang: lang,
                      categoryId: c.id,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
