import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../wallpaper_studio/data/hadith_layer.dart' show hadithArabicFont;
import '../data/hadith_store.dart';
import '../data/hadith_user_state.dart';
import 'hadith_reader_screen.dart';

String placementLabel(HadithRow r) {
  if (r.book == null) return 'Not placed in a book';
  final b = 'Book ${r.book}';
  if (r.bookSource == 'range') {
    return "$b (derived from the source's book ranges)";
  }
  return r.hno == null ? b : '$b, no. ${r.hno}';
}

/// English book name from the source file's own section list, or null.
String? bookNameFor(HadithStore s, int? book) {
  if (book == null) return null;
  try {
    final raw = s.meta['books_json'];
    if (raw == null || raw.isEmpty) return null;
    final m = jsonDecode(raw) as Map<String, dynamic>;
    final v = m['$book'];
    final t = v == null ? '' : '$v'.trim();
    return t.isEmpty ? null : t;
  } catch (_) {
    return null;
  }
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
  HadithUserState? _user;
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
    _loadUser();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    try {
      final u = await HadithUserState.open(widget.store.collection);
      if (!mounted) return;
      setState(() => _user = u);
    } catch (_) {
      // Bookmark marks are optional; the list works without them.
    }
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

  Widget? _header(ColorScheme cs) {
    final name = bookNameFor(widget.store, widget.book);
    if (name == null) return null;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
        NoorSpacing.md,
        NoorSpacing.sm,
        NoorSpacing.md,
        NoorSpacing.xs,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: NoorSpacing.md,
        vertical: NoorSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: cs.primary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.secondary.withValues(alpha: 0.85)),
      ),
      child: Text(
        name,
        style: TextStyle(
          color: cs.onPrimary,
          fontWeight: FontWeight.w800,
          fontSize: 17,
        ),
      ),
    );
  }

  bool _previewIsUrdu(HadithRow r) =>
      !(widget.store.hasEnglish && (r.en ?? '').trim().isNotEmpty);

  /// English first, then Urdu; null when no translation is installed.
  String? _previewTranslation(HadithRow r) {
    if (widget.store.hasEnglish && (r.en ?? '').trim().isNotEmpty) {
      return r.en!.trim();
    }
    if (widget.store.hasUrdu && (r.ur ?? '').trim().isNotEmpty) {
      return r.ur!.trim();
    }
    return null;
  }

  Widget _item(HadithRow r, ColorScheme cs) {
    final saved = _user?.isBookmarked(r.id) ?? false;
    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: NoorSpacing.md,
        vertical: 5,
      ),
      elevation: 0,
      color: cs.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: cs.secondary.withValues(alpha: 0.32)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => HadithReaderScreen(
                row: r,
                collection: widget.store.collection,
                store: widget.store,
              ),
            ),
          );
          if (mounted) await _loadUser();
        },
        child: Padding(
          padding: const EdgeInsets.all(NoorSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(NoorRadius.chip),
                      border: Border.all(
                        color: cs.secondary.withValues(alpha: 0.85),
                      ),
                    ),
                    child: Text(
                      '#${r.id}',
                      style: TextStyle(
                        color: cs.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (saved)
                    Icon(Icons.bookmark_rounded, color: cs.secondary, size: 20),
                ],
              ),
              const SizedBox(height: NoorSpacing.xs),
              Text(
                r.ar,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                style: const TextStyle(
                  fontFamily: hadithArabicFont,
                  fontSize: 21,
                  height: 2.0,
                ),
              ),
              if (_previewTranslation(r) != null) ...[
                const SizedBox(height: NoorSpacing.sm),
                Text(
                  _previewIsUrdu(r) ? 'اردو ترجمہ' : 'English translation',
                  style: TextStyle(
                    color: cs.secondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _previewTranslation(r)!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textDirection: _previewIsUrdu(r)
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  style: TextStyle(
                    fontFamily: _previewIsUrdu(r) ? 'NotoNastaliqUrdu' : null,
                    fontSize: _previewIsUrdu(r) ? 17 : 14.5,
                    height: _previewIsUrdu(r) ? 2.1 : 1.55,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: NoorSpacing.xs),
              Text(
                placementLabel(r),
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5),
              ),
              if ((r.chapterTitle ?? '').trim().isNotEmpty)
                Text(
                  r.chapterTitle!,
                  style: TextStyle(color: cs.primary, fontSize: 12.5),
                ),
            ],
          ),
        ),
      ),
    );
  }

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
      final header = _header(cs);
      body = Column(
        children: [
          ?header,
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.only(bottom: NoorSpacing.md),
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
                return _item(_rows[i], cs);
              },
            ),
          ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: body,
    );
  }
}
