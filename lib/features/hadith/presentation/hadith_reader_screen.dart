import 'package:flutter/material.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../wallpaper_studio/data/hadith_layer.dart' show hadithArabicFont;
import '../data/hadith_store.dart';
import '../data/hadith_user_state.dart';
import 'hadith_list_screen.dart' show placementLabel;

class HadithReaderScreen extends StatefulWidget {
  const HadithReaderScreen({
    super.key,
    required this.row,
    required this.collection,
    required this.store,
  });

  final HadithRow row;
  final String collection;
  final HadithStore store;

  @override
  State<HadithReaderScreen> createState() => _HadithReaderScreenState();
}

class _HadithReaderScreenState extends State<HadithReaderScreen> {
  late HadithRow _row = widget.row;
  HadithUserState? _user;
  bool _bookmarked = false;
  bool _busy = false;
  String? _prevId;
  String? _nextId;
  String? _message;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final u = await HadithUserState.open(widget.collection);
      await u.setLastRead(_row.id);
      if (!mounted) return;
      setState(() {
        _user = u;
        _bookmarked = u.isBookmarked(_row.id);
      });
    } catch (_) {
      // Bookmarks and reading position are optional; reading still works.
    }
    await _neighbours();
  }

  Future<void> _neighbours() async {
    try {
      final p = await widget.store.adjacentId(_row.id, next: false);
      final n = await widget.store.adjacentId(_row.id, next: true);
      if (!mounted) return;
      setState(() {
        _prevId = p;
        _nextId = n;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Could not check the neighbouring hadith.');
    }
  }

  Future<void> _go(String? id) async {
    if (id == null || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final r = await widget.store.byId(id);
      if (r == null) throw StateError('missing');
      await _user?.setLastRead(r.id);
      if (!mounted) return;
      setState(() {
        _row = r;
        _bookmarked = _user?.isBookmarked(r.id) ?? false;
        _busy = false;
      });
      await _neighbours();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'Could not open that hadith.';
      });
    }
  }

  Future<void> _toggle() async {
    final u = _user;
    if (u == null) return;
    final now = await u.toggleBookmark(_row.id);
    if (!mounted) return;
    setState(() => _bookmarked = now);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('Hadith ${_row.id}'),
        actions: [
          IconButton(
            tooltip: _bookmarked ? 'Remove bookmark' : 'Bookmark',
            onPressed: _user == null ? null : _toggle,
            icon: Icon(
              _bookmarked
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_outline_rounded,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(NoorSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SelectableText(
              _row.ar,
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                fontFamily: hadithArabicFont,
                fontSize: 24,
                height: 2.0,
              ),
            ),
            const SizedBox(height: NoorSpacing.lg),
            Text(
              widget.collection,
              style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800),
            ),
            Text('Hadith ${_row.id}'),
            Text(placementLabel(_row)),
            if (_message != null) ...[
              const SizedBox(height: NoorSpacing.md),
              Text(_message!, style: TextStyle(color: cs.error)),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: (_prevId == null || _busy)
                    ? null
                    : () => _go(_prevId),
                icon: const Icon(Icons.chevron_left_rounded),
                label: const Text('Previous'),
              ),
              TextButton.icon(
                onPressed: (_nextId == null || _busy)
                    ? null
                    : () => _go(_nextId),
                icon: const Icon(Icons.chevron_right_rounded),
                label: const Text('Next'),
                iconAlignment: IconAlignment.end,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
