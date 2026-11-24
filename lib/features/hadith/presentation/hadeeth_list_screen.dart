import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../data/hadeeth_store.dart';
import 'hadeeth_reader_screen.dart';

String categoryTitle(HadeethCategory c, String lang) =>
    c.title(lang) ?? c.titleEn ?? c.titleAr ?? c.id;

TextDirection dirFor(String lang) =>
    lang == 'en' ? TextDirection.ltr : TextDirection.rtl;

/// A category (its sub-categories, then its hadith) or, with [search], a
/// search over the Arabic and Urdu text. Titles are shown as stored.
class HadeethListScreen extends StatefulWidget {
  const HadeethListScreen({
    super.key,
    required this.store,
    required this.title,
    required this.lang,
    this.categoryId,
    this.search = false,
  }) : assert(search || categoryId != null);

  final HadeethStore store;
  final String title;
  final String lang;
  final String? categoryId;
  final bool search;

  @override
  State<HadeethListScreen> createState() => _HadeethListScreenState();
}

class _HadeethListScreenState extends State<HadeethListScreen> {
  static const _pageSize = 30;
  final _items = <HadeethListItem>[];
  final _scroll = ScrollController();
  Timer? _debounce;
  List<HadeethCategory> _children = const [];
  String _query = '';
  bool _loading = false;
  bool _done = false;
  bool _error = false;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.hasClients && _scroll.position.extentAfter < 600) _more();
    });
    if (!widget.search) {
      _loadChildren();
      _more();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadChildren() async {
    try {
      final c = await widget.store.categories(parentId: widget.categoryId);
      if (!mounted) return;
      setState(() => _children = c);
    } catch (_) {
      // Sub-categories are optional; the hadith list still works.
    }
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      _gen++;
      setState(() {
        _query = v;
        _items.clear();
        _done = false;
        _loading = false;
        _error = false;
      });
      _more();
    });
  }

  Future<void> _more() async {
    if (_loading || _done) return;
    if (widget.search && _query.trim().isEmpty) return;
    final gen = _gen;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final page = widget.search
          ? await widget.store.search(
              _query,
              lang: widget.lang,
              limit: _pageSize,
              offset: _items.length,
            )
          : await widget.store.page(
              widget.categoryId!,
              lang: widget.lang,
              limit: _pageSize,
              offset: _items.length,
            );
      if (!mounted || gen != _gen) return;
      setState(() {
        _items.addAll(page);
        _done = page.length < _pageSize;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || gen != _gen) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  void _openReader(String id) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HadeethReaderScreen(
          store: widget.store,
          id: id,
          lang: widget.lang,
          categoryId: widget.search ? null : widget.categoryId,
        ),
      ),
    );
  }

  Widget _footer() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(NoorSpacing.md),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error) {
      return TextButton.icon(
        onPressed: _more,
        icon: const Icon(Icons.replay_rounded),
        label: const Text('Could not load. Retry'),
      );
    }
    if (_items.isEmpty && _children.isEmpty) {
      final empty = widget.search && _query.trim().isEmpty
          ? 'Type to search the Arabic or Urdu text.'
          : 'Nothing found.';
      return Padding(
        padding: const EdgeInsets.all(NoorSpacing.lg),
        child: Text(empty, textAlign: TextAlign.center),
      );
    }
    return const SizedBox(height: NoorSpacing.lg);
  }

  @override
  Widget build(BuildContext context) {
    final dir = dirFor(widget.lang);
    return Scaffold(
      appBar: AppBar(
        title: widget.search
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search hadith',
                  border: InputBorder.none,
                ),
                onChanged: _onChanged,
              )
            : Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: ListView.builder(
        controller: _scroll,
        itemCount: _children.length + _items.length + 1,
        itemBuilder: (context, i) {
          if (i < _children.length) {
            final c = _children[i];
            final t = categoryTitle(c, widget.lang);
            return ListTile(
              title: Text(t, textDirection: dir),
              trailing: c.count == null ? null : Text('${c.count}'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => HadeethListScreen(
                    store: widget.store,
                    title: t,
                    lang: widget.lang,
                    categoryId: c.id,
                  ),
                ),
              ),
            );
          }
          final j = i - _children.length;
          if (j < _items.length) {
            final it = _items[j];
            return ListTile(
              title: Text(
                it.title ?? 'Hadith ${it.id}',
                textDirection: dir,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => _openReader(it.id),
            );
          }
          return _footer();
        },
      ),
    );
  }
}
