import 'package:flutter/material.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../wallpaper_studio/data/hadith_layer.dart' show hadithArabicFont;
import '../data/hadith_store.dart';
import '../data/hadith_user_state.dart';
import 'hadith_list_screen.dart' show placementLabel;
import 'hadith_reader_screen.dart';

class HadithBookmarksScreen extends StatefulWidget {
  const HadithBookmarksScreen({super.key, required this.store});

  final HadithStore store;

  @override
  State<HadithBookmarksScreen> createState() => _HadithBookmarksScreenState();
}

class _HadithBookmarksScreenState extends State<HadithBookmarksScreen> {
  late Future<List<HadithRow>> _rows = _load();

  Future<List<HadithRow>> _load() async {
    final user = await HadithUserState.open(widget.store.collection);
    final out = <HadithRow>[];
    for (final id in user.bookmarks) {
      final r = await widget.store.byId(id);
      if (r != null) out.add(r);
    }
    return out;
  }

  Widget _note(String text, {bool retry = false}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(NoorSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (retry)
            TextButton.icon(
              onPressed: () => setState(() => _rows = _load()),
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Retry'),
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Hadith bookmarks')),
      body: FutureBuilder<List<HadithRow>>(
        future: _rows,
        builder: (context, snap) {
          if (snap.hasError) {
            return _note('Could not load bookmarks.', retry: true);
          }
          final rows = snap.data;
          if (rows == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (rows.isEmpty) return _note('No bookmarks yet.');
          return ListView.builder(
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final r = rows[i];
              return ListTile(
                title: SizedBox(
                  width: double.infinity,
                  child: Text(
                    r.ar,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontFamily: hadithArabicFont,
                      fontSize: 18,
                      height: 1.8,
                    ),
                  ),
                ),
                subtitle: Text(
                  'Hadith ${r.id} · ${placementLabel(r)}',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                onTap: () => Navigator.of(context)
                    .push(
                      MaterialPageRoute<void>(
                        builder: (_) => HadithReaderScreen(
                          row: r,
                          collection: widget.store.collection,
                          store: widget.store,
                        ),
                      ),
                    )
                    .then((_) {
                      if (mounted) setState(() => _rows = _load());
                    }),
              );
            },
          );
        },
      ),
    );
  }
}
