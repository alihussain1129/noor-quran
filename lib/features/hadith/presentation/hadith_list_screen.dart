import 'package:flutter/material.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../wallpaper_studio/data/hadith_layer.dart' show hadithArabicFont;
import '../data/hadith_store.dart';
import 'hadith_reader_screen.dart';

String placementLabel(HadithRow r) {
  if (r.book == null) return 'Not placed in a book';
  final b = 'Book ${r.book}';
  if (r.bookSource == 'range') {
    return "$b (derived from the source's book ranges)";
  }
  return r.hno == null ? b : '$b, no. ${r.hno}';
}

class HadithListScreen extends StatefulWidget {
  const HadithListScreen({
    super.key,
    required this.store,
    required this.title,
    this.book,
    this.unplaced = false,
  });

  final HadithStore store;
  final String title;
  final int? book;
  final bool unplaced;

  @override
  State<HadithListScreen> createState() => _HadithListScreenState();
}

class _HadithListScreenState extends State<HadithListScreen> {
  static const _pageSize = 40;
  final _rows = <HadithRow>[];
  final _scroll = ScrollController();
  bool _loading = false;
  bool _done = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) {
        _more();
      }
    });
    _more();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _more() async {
    if (_loading || _done) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.store.page(
        book: widget.book,
        unplaced: widget.unplaced,
        limit: _pageSize,
        offset: _rows.length,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _rows.addAll(page);
        _done = page.length < _pageSize;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = e;
        _loading = false;
      });
    }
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
              onPressed: _more,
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
    Widget body;
    if (_rows.isEmpty && _error != null) {
      body = _note('Could not load these hadith.', retry: true);
    } else if (_rows.isEmpty && _loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_rows.isEmpty) {
      body = _note('No hadith in this section.');
    } else {
      body = ListView.builder(
        controller: _scroll,
        itemCount: _rows.length + ((_loading || _error != null) ? 1 : 0),
        itemBuilder: (context, i) {
          if (i >= _rows.length) {
            return _error != null
                ? _note('Could not load more.', retry: true)
                : const Padding(
                    padding: EdgeInsets.all(NoorSpacing.md),
                    child: Center(child: CircularProgressIndicator()),
                  );
          }
          final r = _rows[i];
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
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => HadithReaderScreen(
                  row: r,
                  collection: widget.store.collection,
                  store: widget.store,
                ),
              ),
            ),
          );
        },
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: body,
    );
  }
}
