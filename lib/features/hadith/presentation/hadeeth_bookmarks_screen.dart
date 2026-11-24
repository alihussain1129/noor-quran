import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../data/hadeeth_providers.dart' show hadeethCollectionKey;
import '../data/hadeeth_store.dart';
import '../data/hadith_user_state.dart';
import 'hadeeth_list_screen.dart' show dirFor;
import 'hadeeth_reader_screen.dart';

/// The hadith the reader has bookmarked, newest first. Stored on the phone, so
/// it works offline.
class HadeethBookmarksScreen extends StatefulWidget {
  const HadeethBookmarksScreen({
    super.key,
    required this.store,
    required this.lang,
  });

  final HadeethStore store;
  final String lang;

  @override
  State<HadeethBookmarksScreen> createState() => _HadeethBookmarksScreenState();
}

class _HadeethBookmarksScreenState extends State<HadeethBookmarksScreen> {
  HadithUserState? _user;
  List<HadeethRecord> _items = const [];
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final u = await HadithUserState.open(hadeethCollectionKey);
      final out = <HadeethRecord>[];
      for (final id in u.bookmarks) {
        final r = await widget.store.byId(id);
        if (r != null) out.add(r);
      }
      if (!mounted) return;
      setState(() {
        _user = u;
        _items = out;
        _loading = false;
        _error = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  void _open(HadeethRecord r) {
    unawaited(
      Navigator.of(context)
          .push(
            MaterialPageRoute<void>(
              builder: (_) => HadeethReaderScreen(
                store: widget.store,
                id: r.id,
                lang: widget.lang,
              ),
            ),
          )
          .then((_) => _load()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dir = dirFor(widget.lang);
    return Scaffold(
      appBar: AppBar(title: const Text('Bookmarks')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error
          ? Center(
              child: TextButton.icon(
                onPressed: () => unawaited(_load()),
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Could not load bookmarks. Retry'),
              ),
            )
          : _items.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(NoorSpacing.lg),
                child: Text('No bookmarks yet.'),
              ),
            )
          : ListView(
              children: [
                for (final r in _items)
                  ListTile(
                    title: Text(
                      r.text(widget.lang)?.title ??
                          r.ar?.title ??
                          'Hadith ${r.id}',
                      textDirection: dir,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      tooltip: 'Remove bookmark',
                      icon: const Icon(Icons.bookmark_remove_outlined),
                      onPressed: () async {
                        await _user?.toggleBookmark(r.id);
                        await _load();
                      },
                    ),
                    onTap: () => _open(r),
                  ),
              ],
            ),
    );
  }
}
