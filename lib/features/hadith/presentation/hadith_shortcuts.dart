import 'package:flutter/material.dart';

import '../data/hadith_store.dart';
import '../data/hadith_user_state.dart';
import 'hadith_bookmarks_screen.dart';
import 'hadith_reader_screen.dart';

class _Info {
  const _Info(this.daily, this.last, this.bookmarks);
  final HadithRow? daily;
  final HadithRow? last;
  final int bookmarks;
}

/// Today's hadith, continue reading and bookmarks. Optional extras: if they
/// cannot load, nothing is shown and the rest of the screen still works.
class HadithShortcuts extends StatefulWidget {
  const HadithShortcuts({super.key, required this.store});

  final HadithStore store;

  @override
  State<HadithShortcuts> createState() => _HadithShortcutsState();
}

class _HadithShortcutsState extends State<HadithShortcuts> {
  late Future<_Info> _info = _load();

  Future<_Info> _load() async {
    final user = await HadithUserState.open(widget.store.collection);
    final lastId = user.lastRead;
    return _Info(
      await widget.store.dailyHadith(DateTime.now()),
      lastId == null ? null : await widget.store.byId(lastId),
      user.bookmarks.length,
    );
  }

  void _refresh() => setState(() => _info = _load());

  void _read(HadithRow r) {
    Navigator.of(context)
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
          if (mounted) _refresh();
        });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Info>(
      future: _info,
      builder: (context, snap) {
        final d = snap.data;
        if (d == null) return const SizedBox.shrink();
        return Column(
          children: [
            if (d.daily != null)
              ListTile(
                leading: const Icon(Icons.wb_sunny_outlined),
                title: const Text("Today's hadith"),
                subtitle: Text('Hadith ${d.daily!.id}'),
                onTap: () => _read(d.daily!),
              ),
            if (d.last != null)
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('Continue reading'),
                subtitle: Text('Hadith ${d.last!.id}'),
                onTap: () => _read(d.last!),
              ),
            ListTile(
              leading: const Icon(Icons.bookmark_outline_rounded),
              title: const Text('Bookmarks'),
              trailing: Text('${d.bookmarks}'),
              onTap: () => Navigator.of(context)
                  .push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          HadithBookmarksScreen(store: widget.store),
                    ),
                  )
                  .then((_) {
                    if (mounted) _refresh();
                  }),
            ),
          ],
        );
      },
    );
  }
}
