import 'package:flutter/material.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../data/hadith_store.dart';
import 'hadith_list_screen.dart';
import 'hadith_search_screen.dart';
import 'hadith_shortcuts.dart';

class _Data {
  const _Data(this.count, this.books, this.unplaced);
  final int count;
  final List<BookSummary> books;
  final int unplaced;
}

const _sourceKeys = <(String, String)>[
  ('Collection', 'collection'),
  ('Digital source', 'sourceRepo'),
  ('Source file', 'sourceFile'),
  ('Source version', 'sourceCommit'),
  ('Retrieved', 'retrievedUtc'),
  ('Imported records', 'imported'),
  ('Data checksum (source file)', 'inputSha256'),
  ('Numbering', 'numbering'),
  ('Book placement', 'bookPlacement'),
  ('Digital redistribution licence', 'licenceNote'),
  ('Authenticity', 'authenticityNote'),
  ('Terms confirmed', 'termsConfirmed'),
];

class HadithHomeScreen extends StatefulWidget {
  const HadithHomeScreen({super.key, required this.store});

  final HadithStore store;

  @override
  State<HadithHomeScreen> createState() => _HadithHomeScreenState();
}

class _HadithHomeScreenState extends State<HadithHomeScreen> {
  late Future<_Data> _data = _load();

  Future<_Data> _load() async => _Data(
    await widget.store.count(),
    await widget.store.books(),
    await widget.store.unplacedCount(),
  );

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

  void _open(String title, {int? book, bool unplaced = false}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HadithListScreen(
          store: widget.store,
          title: title,
          book: book,
          unplaced: unplaced,
        ),
      ),
    );
  }

  void _search() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => HadithSearchScreen(store: widget.store),
    ),
  );

  Widget _header(_Data d, HadithStore s, ColorScheme cs) {
    final isBukhari = s.collection == 'Sahih al-Bukhari';
    final note = s.meta['authenticityNote'] ?? '';
    return Container(
      padding: const EdgeInsets.all(NoorSpacing.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            cs.primary,
            Color.alphaBlend(Colors.black.withValues(alpha: 0.28), cs.primary),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: cs.secondary.withValues(alpha: 0.85),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.collection,
            style: TextStyle(
              color: cs.onPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 20,
            ),
          ),
          if (isBukhari) ...[
            const SizedBox(height: NoorSpacing.xs),
            Text(
              '\u0635\u062D\u064A\u062D \u0627\u0644\u0628\u062E\u0627\u0631\u064A',
              textDirection: TextDirection.rtl,
              style: TextStyle(color: cs.secondary, fontSize: 30, height: 1.5),
            ),
            Text(
              "Compiled by Imam Muhammad ibn Isma'il al-Bukhari",
              style: TextStyle(color: cs.onPrimary.withValues(alpha: 0.88)),
            ),
          ],
          const SizedBox(height: NoorSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(NoorRadius.chip),
              border: Border.all(color: cs.secondary),
            ),
            child: Text(
              '${d.count} hadith · ${d.books.length} books',
              style: TextStyle(
                color: cs.secondary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: NoorSpacing.xs),
            Text(
              note,
              style: TextStyle(
                color: cs.onPrimary.withValues(alpha: 0.75),
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _searchBar(ColorScheme cs) => Material(
    color: cs.surfaceContainerHighest,
    borderRadius: BorderRadius.circular(NoorRadius.chip),
    child: InkWell(
      borderRadius: BorderRadius.circular(NoorRadius.chip),
      onTap: _search,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: NoorSpacing.md,
          vertical: 14,
        ),
        child: Row(
          children: [
            Icon(Icons.manage_search_rounded, color: cs.onSurfaceVariant),
            const SizedBox(width: 10),
            Text(
              'Search the Arabic text',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _tile(
    ColorScheme cs, {
    required String title,
    String? subtitle,
    required int count,
    required IconData icon,
    required VoidCallback onTap,
  }) => Card(
    margin: const EdgeInsets.only(bottom: NoorSpacing.sm),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: NoorSpacing.md,
          vertical: 12,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: cs.primary.withValues(alpha: 0.10),
                border: Border.all(color: cs.secondary.withValues(alpha: 0.7)),
              ),
              child: Icon(icon, color: cs.primary, size: 22),
            ),
            const SizedBox(width: NoorSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 13.5,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              '$count',
              style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800),
            ),
            Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    ),
  );

  Widget _body(_Data d) {
    final s = widget.store;
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(NoorSpacing.md),
      children: [
        _header(d, s, cs),
        const SizedBox(height: NoorSpacing.md),
        _searchBar(cs),
        const SizedBox(height: NoorSpacing.sm),
        HadithShortcuts(store: s),
        const SizedBox(height: NoorSpacing.sm),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, NoorSpacing.sm, 4, 8),
          child: Text(
            'Books',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: cs.primary,
            ),
          ),
        ),
        for (final b in d.books)
          _tile(
            cs,
            title: bookNameFor(s, b.book) ?? 'Book ${b.book}',
            subtitle: bookNameFor(s, b.book) == null ? null : 'Book ${b.book}',
            count: b.count,
            icon: Icons.menu_book_rounded,
            onTap: () => _open(
              bookNameFor(s, b.book) ?? 'Book ${b.book}',
              book: b.book,
            ),
          ),
        if (d.unplaced > 0)
          _tile(
            cs,
            title: 'Not placed in a book',
            count: d.unplaced,
            icon: Icons.folder_open_rounded,
            onTap: () => _open('Not placed in a book', unplaced: true),
          ),
        const SizedBox(height: NoorSpacing.md),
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
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (!widget.store.termsConfirmed) {
      body = _note(
        'A hadith file is installed, but its terms have not been confirmed, '
        'so no hadith is shown.',
      );
    } else {
      body = FutureBuilder<_Data>(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) {
            return _note('Could not open the hadith library.', retry: true);
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return _body(snap.data!);
        },
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Hadith',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
        actions: [
          if (widget.store.termsConfirmed)
            IconButton(
              tooltip: 'Search',
              icon: const Icon(Icons.search_rounded),
              onPressed: _search,
            ),
        ],
      ),
      body: body,
    );
  }
}
