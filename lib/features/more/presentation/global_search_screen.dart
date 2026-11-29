import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/content/content_providers.dart';
import '../../duas/presentation/dua_list_screen.dart';
import '../../hadith/data/hadith_providers.dart';
import '../../hadith/data/hadith_store.dart';
import '../../hadith/presentation/hadith_reader_screen.dart';
import '../../quran/data/surah_names.dart';

class _GlobalHit {
  const _GlobalHit({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.body,
    this.surah,
    this.ayah,
    this.packId,
    this.category,
    this.hadith,
  });

  final String kind;
  final String title;
  final String subtitle;
  final String body;
  final int? surah;
  final int? ayah;
  final String? packId;
  final String? category;
  final HadithRow? hadith;
}

class _GlobalResults {
  const _GlobalResults({
    this.quran = const [],
    this.tafseer = const [],
    this.hadith = const [],
    this.duas = const [],
  });

  final List<_GlobalHit> quran;
  final List<_GlobalHit> tafseer;
  final List<_GlobalHit> hadith;
  final List<_GlobalHit> duas;

  bool get isEmpty =>
      quran.isEmpty && tafseer.isEmpty && hadith.isEmpty && duas.isEmpty;
}

/// Searches all content currently installed on this device. Each source is
/// queried independently so an absent optional library does not hide results
/// from the other libraries.
class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  String _escapeLike(String value) => value
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
  int _generation = 0;
  bool _loading = false;
  String? _error;
  _GlobalResults _results = const _GlobalResults();

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    final generation = ++_generation;
    final q = value.trim();

    setState(() {
      _query = q;
      _loading = q.length >= 2;
      _error = null;
      _results = const _GlobalResults();
    });

    if (q.length < 2) return;

    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => _search(q, generation),
    );
  }

  Future<void> _search(String value, int generation) async {
    final q = value.trim();
    if (!mounted || generation != _generation || q.length < 2) return;

    try {
      final db = ref.read(databaseProvider);
      final like = '%${_escapeLike(q)}%';
      late List<Map<String, Object?>> quranRows;
      late List<Map<String, Object?>> tafseerRows;
      late List<Map<String, Object?>> duaRows;
      late List<HadithRow> hadithRows;
      HadithStore? hadithStore;

      await Future.wait<void>([
        db
            .rawQuery(
              '''SELECT a.surah, a.ayah, a.text AS arabic,
                    t.text AS translation, p.title AS pack_title
             FROM quran_ayah a
             LEFT JOIN translation_text t
               ON t.surah = a.surah AND t.ayah = a.ayah
             LEFT JOIN translation_pack p ON p.id = t.pack_id
             WHERE a.text LIKE ? ESCAPE '\\'
                OR t.text LIKE ? ESCAPE '\\'
                OR t.footnotes LIKE ? ESCAPE '\\'
             ORDER BY a.surah, a.ayah, p.id LIMIT 30''',
              [like, like, like],
            )
            .then((rows) => quranRows = rows),
        db
            .rawQuery(
              '''SELECT e.pack_id, e.surah, e.ayah_start, e.ayah_end,
                    e.body, p.title
             FROM tafseer_entry e JOIN tafseer_pack p ON p.id = e.pack_id
             WHERE e.body LIKE ? ESCAPE '\\'
             ORDER BY e.surah, e.ayah_start LIMIT 20''',
              [like],
            )
            .then((rows) => tafseerRows = rows),
        db
            .rawQuery(
              '''SELECT e.pack_id, e.entry_id, e.category, e.title, e.arabic,
                    e.transliteration, e.translations_json, e.reference,
                    p.title AS pack_title
             FROM dua_entry e JOIN dua_pack p ON p.id = e.pack_id
             WHERE e.arabic LIKE ? ESCAPE '\\'
                OR COALESCE(e.title, '') LIKE ? ESCAPE '\\'
                OR COALESCE(e.transliteration, '') LIKE ? ESCAPE '\\'
                OR COALESCE(e.translations_json, '') LIKE ? ESCAPE '\\'
             ORDER BY e.category, e.sort LIMIT 20''',
              [like, like, like, like],
            )
            .then((rows) => duaRows = rows),
        () async {
          hadithStore = await ref.read(hadithStoreProvider.future);
          hadithRows = hadithStore == null
              ? const <HadithRow>[]
              : await hadithStore!.search(q, limit: 20);
        }(),
      ]);

      if (!mounted || generation != _generation) return;

      final next = _GlobalResults(
        quran: [
          for (final r in quranRows)
            _GlobalHit(
              kind: 'Quran',
              title:
                  '${surahNames[(r['surah'] as int) - 1]} · ${r['surah']}:${r['ayah']}',
              subtitle: (r['pack_title'] as String?) ?? 'Quran Arabic',
              body: ((r['translation'] as String?)?.trim().isNotEmpty ?? false)
                  ? '${r['arabic']}\n${r['translation']}'
                  : r['arabic'] as String,
              surah: r['surah'] as int,
              ayah: r['ayah'] as int,
            ),
        ],
        tafseer: [
          for (final r in tafseerRows)
            _GlobalHit(
              kind: 'Tafseer',
              title:
                  '${surahNames[(r['surah'] as int) - 1]} · ${r['surah']}:${r['ayah_start']}-${r['ayah_end']}',
              subtitle: r['title'] as String,
              body: r['body'] as String,
              surah: r['surah'] as int,
              ayah: r['ayah_start'] as int,
              packId: r['pack_id'] as String,
            ),
        ],
        hadith: [
          for (final r in hadithRows)
            _GlobalHit(
              kind: 'Hadith',
              title: 'Hadith ${r.id}',
              subtitle: hadithStore?.collection ?? 'Installed Hadith source',
              body: [
                r.ar,
                if (r.ur != null) r.ur!,
                if (r.en != null) r.en!,
              ].join('\n'),
              hadith: r,
            ),
        ],
        duas: [
          for (final r in duaRows)
            _GlobalHit(
              kind: 'Dua',
              title: (r['title'] as String?)?.trim().isNotEmpty == true
                  ? r['title'] as String
                  : r['category'] as String,
              subtitle:
                  '${r['pack_title']} · ${r['reference'] ?? 'Reference not supplied'}',
              body: [r['arabic'], r['transliteration'], r['translations_json']]
                  .whereType<String>()
                  .where((s) => s.trim().isNotEmpty)
                  .join('\n'),
              category: r['category'] as String,
            ),
        ],
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _results = next;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = 'Some installed content could not be searched. Check the content database and try again.';
      });
    }
  }

  void _open(_GlobalHit hit) {
    switch (hit.kind) {
      case 'Quran':
        context.push('/quran/surah/${hit.surah}?ayah=${hit.ayah}');
        break;
      case 'Tafseer':
        context.push(
          '/quran/tafseer/${hit.surah}/${hit.ayah}?pack=${Uri.encodeQueryComponent(hit.packId!)}',
        );
        break;
      case 'Hadith':
        final store = ref
            .read(hadithStoreProvider)
            .when(
              data: (value) => value,
              loading: () => null,
              error: (_, _) => null,
            );
        if (store != null && hit.hadith != null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => HadithReaderScreen(
                row: hit.hadith!,
                collection: store.collection,
                store: store,
              ),
            ),
          );
        }
        break;
      case 'Dua':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DuaListScreen(category: hit.category!),
          ),
        );
        break;
    }
  }

  Widget _section(String title, IconData icon, List<_GlobalHit> hits) {
    if (hits.isEmpty) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: NoorSpacing.md),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NoorSpacing.md,
                NoorSpacing.md,
                NoorSpacing.md,
                NoorSpacing.xs,
              ),
              child: Row(
                children: [
                  Icon(icon, color: cs.primary),
                  const SizedBox(width: 8),
                  Text(
                    '$title (${hits.length})',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            for (final hit in hits)
              ListTile(
                title: Text(
                  hit.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hit.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      hit.body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textDirection: hit.kind == 'Quran' || hit.kind == 'Dua'
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                    ),
                  ],
                ),
                onTap: () => _open(hit),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.search,
        decoration: const InputDecoration(
          hintText: 'Search Quran, translations, Tafseer, Hadith and Duas',
          border: InputBorder.none,
        ),
        onChanged: _changed,
        onSubmitted: _changed,
      ),
    ),
    body: _query.length < 2
        ? const Center(
            child: Padding(
              padding: EdgeInsets.all(NoorSpacing.lg),
              child: Text(
                'Search all content installed on this device. At least two characters are required.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        : _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(NoorSpacing.lg),
              child: Text(_error!, textAlign: TextAlign.center),
            ),
          )
        : _results.isEmpty
        ? const Center(child: Text('No matches in the installed content.'))
        : ListView(
            padding: const EdgeInsets.all(NoorSpacing.md),
            children: [
              _section(
                'Quran & translations',
                Icons.menu_book_rounded,
                _results.quran,
              ),
              _section('Tafseer', Icons.auto_stories_rounded, _results.tafseer),
              _section('Hadith', Icons.format_quote_rounded, _results.hadith),
              _section(
                'Duas & Adhkar',
                Icons.volunteer_activism_rounded,
                _results.duas,
              ),
            ],
          ),
  );
}
