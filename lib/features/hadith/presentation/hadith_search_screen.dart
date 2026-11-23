import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../wallpaper_studio/data/hadith_layer.dart' show hadithArabicFont;
import '../data/hadith_store.dart';
import 'hadith_list_screen.dart' show placementLabel;
import 'hadith_reader_screen.dart';

/// Searches the Arabic text of the installed hadith database.
/// Every word typed must appear. Diacritics and hamza forms are ignored.
class HadithSearchScreen extends StatefulWidget {
  const HadithSearchScreen({super.key, required this.store});

  final HadithStore store;

  @override
  State<HadithSearchScreen> createState() => _HadithSearchScreenState();
}

class _HadithSearchScreenState extends State<HadithSearchScreen> {
  static const _pageSize = 40;
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final _rows = <HadithRow>[];
  Timer? _debounce;
  String _query = '';
  bool _loading = false;
  bool _done = false;
  bool _error = false;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.hasClients && _scroll.position.extentAfter < 600) {
        _more();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () => _start(v));
  }

  void _start(String v) {
    if (!mounted) return;
    _gen++;
    setState(() {
      _query = v.trim();
      _rows.clear();
      _done = false;
      _error = false;
      _loading = false;
    });
    if (_query.isNotEmpty) {
      _more();
    }
  }

  Future<void> _more() async {
    if (_loading || _done || _query.isEmpty) return;
    final gen = _gen;
    final q = _query;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final page = await widget.store.search(
        q,
        limit: _pageSize,
        offset: _rows.length,
      );
      if (!mounted || gen != _gen) return;
      setState(() {
        _rows.addAll(page);
        _done = page.length < _pageSize;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || gen != _gen) return;
      setState(() {
        _error = true;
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

  Widget _body() {
    final cs = Theme.of(context).colorScheme;
    if (_query.isEmpty) {
      return _note('Type Arabic words. Every word must appear in the hadith.');
    }
    if (_rows.isEmpty && _error) {
      return _note('Could not search the hadith.', retry: true);
    }
    if (_rows.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_rows.isEmpty) {
      return _note('No hadith match your search.');
    }
    return ListView.builder(
      controller: _scroll,
      itemCount: _rows.length + ((_loading || _error) ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= _rows.length) {
          return _error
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Search Arabic text',
            border: InputBorder.none,
          ),
          onChanged: _onChanged,
          onSubmitted: (v) {
            _debounce?.cancel();
            _start(v);
          },
        ),
      ),
      body: _body(),
    );
  }
}
