import 'package:flutter/material.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../data/hadeeth_store.dart';
import 'hadeeth_list_screen.dart';
import 'hadeeth_reader_screen.dart';

const _sourceKeys = <(String, String)>[
  ('Collection', 'collection'),
  ('Source', 'source'),
  ('Source link', 'sourceUrl'),
  ('Terms', 'terms'),
  ('Built', 'builtAtUtc'),
  ('Imported records', 'imported'),
  ('Data checksum', 'rawSha256'),
];

class _Data {
  const _Data(this.count, this.categories, this.daily);
  final int count;
  final List<HadeethCategory> categories;
  final HadeethRecord? daily;
}

class HadeethHomeScreen extends StatefulWidget {
  const HadeethHomeScreen({super.key, required this.store});
  final HadeethStore store;

  @override
  State<HadeethHomeScreen> createState() => _HadeethHomeScreenState();
}

class _HadeethHomeScreenState extends State<HadeethHomeScreen> {
  String _lang = 'ur';
  late Future<_Data> _data = _load();

  Future<_Data> _load() async {
    final s = widget.store;
    final id = await s.dailyId(DateTime.now());
    return _Data(
      await s.count(),
      await s.categories(),
      id == null ? null : await s.byId(id),
    );
  }

  void _push(Widget w) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));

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

  Widget _body(_Data d) {
    final s = widget.store;
    final cs = Theme.of(context).colorScheme;
    final dir = dirFor(_lang);
    final daily = d.daily;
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
                  s.collection.isEmpty ? 'HadeethEnc' : s.collection,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: NoorSpacing.xs),
                Text(
                  '${d.count} hadith · ${d.categories.length} sections',
                  style: TextStyle(
                    color: cs.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: NoorSpacing.sm),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'ur', label: Text('Urdu')),
                    ButtonSegment(value: 'en', label: Text('English')),
                  ],
                  selected: {_lang},
                  onSelectionChanged: (v) => setState(() => _lang = v.first),
                ),
              ],
            ),
          ),
        ),
        if (daily != null)
          Card(
            child: ListTile(
              title: const Text('Hadith of the day'),
              subtitle: Text(
                daily.text(_lang)?.title ??
                    daily.ar?.title ??
                    'Hadith ${daily.id}',
                textDirection: dir,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => _push(
                HadeethReaderScreen(store: s, id: daily.id, lang: _lang),
              ),
            ),
          ),
        const SizedBox(height: NoorSpacing.sm),
        for (final c in d.categories)
          ListTile(
            title: Text(categoryTitle(c, _lang), textDirection: dir),
            trailing: c.count == null ? null : Text('${c.count}'),
            onTap: () => _push(
              HadeethListScreen(
                store: s,
                title: categoryTitle(c, _lang),
                lang: _lang,
                categoryId: c.id,
              ),
            ),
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
    final s = widget.store;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Hadith',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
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
