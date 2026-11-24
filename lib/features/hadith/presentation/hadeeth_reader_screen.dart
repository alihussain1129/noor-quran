import 'package:flutter/material.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../wallpaper_studio/data/hadith_layer.dart'
    show hadithArabicFont, hadithEnglishFont, hadithUrduFont;
import '../data/hadeeth_providers.dart' show hadeethCollectionKey;
import '../data/hadeeth_store.dart';
import '../data/hadith_user_state.dart';

bool _has(String? s) => s != null && s.trim().isNotEmpty;

/// One hadith: the Arabic record, then the chosen translation. Every text is
/// shown exactly as stored. Where the translation was made from different
/// Arabic wording, that wording is shown separately and nothing is merged.
class HadeethReaderScreen extends StatefulWidget {
  const HadeethReaderScreen({
    super.key,
    required this.store,
    required this.id,
    required this.lang,
    this.categoryId,
  });

  final HadeethStore store;
  final String id;
  final String lang;
  final String? categoryId;

  @override
  State<HadeethReaderScreen> createState() => _HadeethReaderScreenState();
}

class _HadeethReaderScreenState extends State<HadeethReaderScreen> {
  late String _lang = widget.lang;
  HadeethRecord? _rec;
  HadithUserState? _user;
  bool _bookmarked = false;
  bool _busy = true;
  bool _error = false;
  String? _prev;
  String? _next;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      _user = await HadithUserState.open(hadeethCollectionKey);
    } catch (_) {
      // Bookmarks are optional; reading still works.
    }
    await _load(widget.id);
  }

  Future<void> _load(String id) async {
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      final r = await widget.store.byId(id);
      if (r == null) throw StateError('missing');
      final adj = await widget.store.adjacent(
        id,
        categoryId: widget.categoryId,
      );
      try {
        await _user?.setLastRead(id);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _rec = r;
        _prev = adj.prev;
        _next = adj.next;
        _bookmarked = _user?.isBookmarked(id) ?? false;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = true;
      });
    }
  }

  Future<void> _toggle() async {
    final u = _user;
    final r = _rec;
    if (u == null || r == null) return;
    final now = await u.toggleBookmark(r.id);
    if (!mounted) return;
    setState(() => _bookmarked = now);
  }

  TextStyle _style(String lang) => lang == 'en'
      ? const TextStyle(
          fontFamily: hadithEnglishFont,
          fontSize: 15,
          height: 1.55,
        )
      : const TextStyle(fontFamily: hadithUrduFont, fontSize: 19, height: 2.0);

  Widget _label(String s) => Padding(
    padding: const EdgeInsets.only(top: NoorSpacing.md, bottom: 4),
    child: Text(
      s,
      style: TextStyle(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  List<Widget> _translation(HadeethText t) {
    final dir = _lang == 'en' ? TextDirection.ltr : TextDirection.rtl;
    final st = _style(_lang);
    Widget body(String s, {TextStyle? style}) =>
        SelectableText(s, textDirection: dir, style: style ?? st);
    return [
      if (_has(t.title))
        body(t.title!, style: st.copyWith(fontWeight: FontWeight.w800)),
      if (_has(t.intro)) body(t.intro!),
      if (_has(t.hadeeth)) body(t.hadeeth!),
      if (_has(t.grade)) ...[_label('Grade'), body(t.grade!)],
      if (_has(t.attribution)) ...[_label('Source'), body(t.attribution!)],
      if (_has(t.explanation)) ...[_label('Explanation'), body(t.explanation!)],
      if (t.hints != null && t.hints!.isNotEmpty) ...[
        _label('Lessons'),
        for (final h in t.hints!) body(h),
      ],
      if (t.wordMeanings != null && t.wordMeanings!.isNotEmpty) ...[
        _label('Word meanings'),
        for (final w in t.wordMeanings!) body('${w.word}: ${w.meaning}'),
      ],
      if (_has(t.arabicVariant))
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Arabic wording this translation follows'),
          children: [
            SelectableText(
              t.arabicVariant!,
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                fontFamily: hadithArabicFont,
                fontSize: 22,
                height: 2.0,
              ),
            ),
          ],
        ),
    ];
  }

  Widget _content(HadeethRecord r) {
    final ar = r.ar;
    final t = r.text(_lang);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(NoorSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ar != null) ...[
            if (_has(ar.intro))
              SelectableText(
                ar.intro!,
                textDirection: TextDirection.rtl,
                style: const TextStyle(
                  fontFamily: hadithArabicFont,
                  fontSize: 22,
                  height: 2.0,
                ),
              ),
            if (_has(ar.hadeeth))
              SelectableText(
                ar.hadeeth!,
                textDirection: TextDirection.rtl,
                style: const TextStyle(
                  fontFamily: hadithArabicFont,
                  fontSize: 24,
                  height: 2.0,
                ),
              ),
            if (_has(ar.grade)) ...[
              _label('Grade (Arabic record)'),
              Text(ar.grade!, textDirection: TextDirection.rtl),
            ],
          ],
          const SizedBox(height: NoorSpacing.md),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'ur', label: Text('Urdu')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {_lang},
            onSelectionChanged: (s) => setState(() => _lang = s.first),
          ),
          const SizedBox(height: NoorSpacing.md),
          if (t == null)
            Text(
              'No ${_lang == 'en' ? 'English' : 'Urdu'} text for this hadith.',
            )
          else
            ..._translation(t),
          if (_has(r.reference)) ...[
            _label('Reference'),
            SelectableText(r.reference!),
          ],
          const SizedBox(height: NoorSpacing.md),
          Text(
            '${widget.store.collection} · Hadith ${r.id}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = _rec;
    return Scaffold(
      appBar: AppBar(
        title: Text('Hadith ${r?.id ?? widget.id}'),
        actions: [
          IconButton(
            tooltip: _bookmarked ? 'Remove bookmark' : 'Bookmark',
            onPressed: _user == null || r == null ? null : _toggle,
            icon: Icon(
              _bookmarked
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_outline_rounded,
            ),
          ),
        ],
      ),
      body: _error
          ? Center(
              child: TextButton.icon(
                onPressed: () => _load(r?.id ?? widget.id),
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Could not open that hadith. Retry'),
              ),
            )
          : r == null
          ? const Center(child: CircularProgressIndicator())
          : _content(r),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: _prev == null || _busy ? null : () => _load(_prev!),
                icon: const Icon(Icons.chevron_left_rounded),
                label: const Text('Previous'),
              ),
              TextButton.icon(
                onPressed: _next == null || _busy ? null : () => _load(_next!),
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
