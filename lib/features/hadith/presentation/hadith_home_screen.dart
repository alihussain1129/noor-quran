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

  Widget _body(_Data d) {
    final s = widget.store;
    final cs = Theme.of(context).colorScheme;
    final isBukhari = s.collection == 'Sahih al-Bukhari';
    return ListView(
      padding: const EdgeInsets.all(NoorSpacing.md),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(NoorSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.collection,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                  ),
                ),
                if (isBukhari) ...[
                  const SizedBox(height: NoorSpacing.xs),
                  const Text(
                    '\u0635\u062D\u064A\u062D \u0627\u0644\u0628\u062E\u0627\u0631\u064A',
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontSize: 22),
                  ),
                  const Text(
                    "Compiled by Imam Muhammad ibn Isma'il al-Bukhari",
                  ),
                ],
                const SizedBox(height: NoorSpacing.sm),
                Text(
                  '${d.count} hadith · ${d.books.length} books',
                  style: TextStyle(
                    color: cs.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: NoorSpacing.xs),
                Text(
                  s.meta['authenticityNote'] ?? '',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: NoorSpacing.md),
        HadithShortcuts(store: s),
        for (final b in d.books)
          ListTile(
            title: Text('Book ${b.book}'),
            trailing: Text('${b.count}'),
            onTap: () => _open('Book ${b.book}', book: b.book),
          ),
        if (d.unplaced > 0)
          ListTile(
            title: const Text('Not placed in a book'),
            trailing: Text('${d.unplaced}'),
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
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => HadithSearchScreen(store: widget.store),
                ),
              ),
            ),
        ],
      ),
      body: body,
    );
  }
}
