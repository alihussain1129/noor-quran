import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../data/surah_meta_data.dart';
import '../data/tafseer_position.dart';
import '../data/tafseer_providers.dart';
import '../data/tafseer_search.dart';
import 'tafseer_screen.dart';

/// Screen labels only. All tafseer text shown here comes from installed packs.
const tafseerSearchStrings = <String, Map<String, String>>{
  'en': {
    'title': 'Search tafseer',
    'hint': 'Search installed tafseer',
    'noPacks':
        'No tafseer pack is installed. Install one from Quran → Tafseer editions.',
    'prompt': 'Type at least 2 characters to search.',
    'noResults': 'No tafseer entry matches your search.',
    'loadMore': 'Show more',
    'error': 'Search failed. Try again.',
    'retry': 'Retry',
    'allSources': 'All sources',
    'continueReading': 'Continue reading',
  },
  'ur': {
    'title': 'تفسیر میں تلاش',
    'hint': 'نصب شدہ تفسیر میں تلاش کریں',
    'noPacks': 'کوئی تفسیر پیک نصب نہیں ہے۔ قرآن ← تفسیر ایڈیشنز سے نصب کریں۔',
    'prompt': 'تلاش کے لیے کم از کم 2 حروف لکھیں۔',
    'noResults': 'تلاش سے کوئی تفسیری اندراج نہیں ملا۔',
    'loadMore': 'مزید دکھائیں',
    'error': 'تلاش ناکام رہی۔ دوبارہ کوشش کریں۔',
    'retry': 'دوبارہ کوشش کریں',
    'allSources': 'تمام ماخذ',
    'continueReading': 'پڑھنا جاری رکھیں',
  },
  'ar': {
    'title': 'البحث في التفسير',
    'hint': 'ابحث في التفسير المثبّت',
    'noPacks': 'لا توجد حزمة تفسير مثبّتة. ثبّت واحدة من القرآن ← إصدارات التفسير.',
    'prompt': 'اكتب حرفين على الأقل للبحث.',
    'noResults': 'لا يوجد إدخال تفسير يطابق بحثك.',
    'loadMore': 'عرض المزيد',
    'error': 'فشل البحث. حاول مرة أخرى.',
    'retry': 'إعادة المحاولة',
    'allSources': 'كل المصادر',
    'continueReading': 'متابعة القراءة',
  },
};

String _t(BuildContext context, String key) {
  final lang = Localizations.localeOf(context).languageCode;
  return tafseerSearchStrings[lang]?[key] ??
      tafseerSearchStrings['en']![key] ??
      key;
}

String _ref(int surah, int start, int end) =>
    '${surahMetaData[surah - 1].transliteration} $surah:$start'
    '${end > start ? '-$end' : ''}';

class TafseerSearchScreen extends ConsumerStatefulWidget {
  const TafseerSearchScreen({super.key});

  @override
  ConsumerState<TafseerSearchScreen> createState() =>
      _TafseerSearchScreenState();
}

class _TafseerSearchScreenState extends ConsumerState<TafseerSearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  int _gen = 0;
  String? _pack;
  List<TafseerSearchHit> _hits = const [];
  bool _loading = false;
  bool _error = false;
  bool _more = false;
  int _next = 0;
  bool _searched = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _run(v));
  }

  Future<void> _run(String raw, {bool append = false}) async {
    final q = raw.trim();
    final gen = ++_gen;
    if (q.length < tafseerSearchMinChars) {
      setState(() {
        _hits = const [];
        _loading = false;
        _error = false;
        _more = false;
        _searched = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = false;
      if (!append) _hits = const [];
    });
    try {
      final page = await ref
          .read(tafseerSearchRepositoryProvider)
          .search(q, packId: _pack, offset: append ? _next : 0);
      if (!mounted || gen != _gen) return;
      setState(() {
        _hits = append ? [..._hits, ...page.hits] : page.hits;
        _more = page.hasMore;
        _next = page.nextOffset;
        _loading = false;
        _searched = true;
      });
    } catch (_) {
      if (!mounted || gen != _gen) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  void _open(String packId, int surah, int ayah) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              TafseerScreen(surah: surah, ayah: ayah, packId: packId),
        ),
      ),
    );
  }

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.all(NoorSpacing.lg),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        height: 1.5,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final packs = ref
        .watch(tafseerPacksProvider)
        .maybeWhen<List<TafseerPack>?>(data: (v) => v, orElse: () => null);
    final last = ref.watch(tafseerLastReadProvider);

    Widget body;
    if (packs == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (packs.isEmpty) {
      body = Center(child: _note(_t(context, 'noPacks')));
    } else {
      final byId = {for (final p in packs) p.id: p};
      final lastPack = last == null ? null : byId[last.packId];
      final q = _controller.text.trim();
      body = ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          TextField(
            controller: _controller,
            maxLength: tafseerSearchMaxChars,
            textInputAction: TextInputAction.search,
            onChanged: _onChanged,
            onSubmitted: (v) {
              _debounce?.cancel();
              unawaited(_run(v));
            },
            decoration: InputDecoration(
              hintText: _t(context, 'hint'),
              prefixIcon: const Icon(Icons.search_rounded),
              counterText: '',
            ),
          ),
          if (last != null && lastPack != null)
            Card(
              margin: const EdgeInsets.only(top: NoorSpacing.sm),
              child: ListTile(
                leading: Icon(Icons.menu_book_outlined, color: cs.primary),
                title: Text(
                  '${_t(context, 'continueReading')}: '
                  '${surahMetaData[last.surah - 1].transliteration} '
                  '${last.surah}:${last.ayah}',
                ),
                subtitle: Text(lastPack.author),
                onTap: () => _open(last.packId, last.surah, last.ayah),
              ),
            ),
          if (packs.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: NoorSpacing.sm),
              child: Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(_t(context, 'allSources')),
                    selected: _pack == null,
                    onSelected: (_) {
                      setState(() => _pack = null);
                      unawaited(_run(_controller.text));
                    },
                  ),
                  for (final p in packs)
                    ChoiceChip(
                      label: Text(p.author),
                      selected: _pack == p.id,
                      onSelected: (_) {
                        setState(() => _pack = p.id);
                        unawaited(_run(_controller.text));
                      },
                    ),
                ],
              ),
            ),
          const SizedBox(height: NoorSpacing.sm),
          for (final h in _hits)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  _ref(h.surah, h.ayahStart, h.ayahEnd),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      h.snippet,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textDirection: byId[h.pack]?.isRtl == true
                          ? TextDirection.rtl
                          : null,
                    ),
                    if (packs.length > 1 && byId[h.pack] != null)
                      Text(
                        byId[h.pack]!.author,
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                  ],
                ),
                onTap: () => _open(h.pack, h.surah, h.ayahStart),
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(NoorSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_error)
            Column(
              children: [
                _note(_t(context, 'error')),
                TextButton.icon(
                  onPressed: () => unawaited(_run(_controller.text)),
                  icon: const Icon(Icons.replay_rounded),
                  label: Text(_t(context, 'retry')),
                ),
              ],
            ),
          if (!_loading && !_error && q.length < tafseerSearchMinChars)
            _note(_t(context, 'prompt')),
          if (!_loading &&
              !_error &&
              q.length >= tafseerSearchMinChars &&
              _searched &&
              _hits.isEmpty)
            _note(_t(context, 'noResults')),
          if (_more && !_loading)
            Center(
              child: TextButton(
                onPressed: () =>
                    unawaited(_run(_controller.text, append: true)),
                child: Text(_t(context, 'loadMore')),
              ),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _t(context, 'title'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      body: body,
    );
  }
}
