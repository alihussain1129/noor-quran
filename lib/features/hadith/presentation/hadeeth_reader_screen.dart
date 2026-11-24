import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../wallpaper_studio/data/hadith_layer.dart'
    show hadithArabicFont, hadithEnglishFont, hadithUrduFont;
import '../data/hadeeth_providers.dart' show hadeethCollectionKey;
import '../data/hadeeth_store.dart';
import '../data/hadith_user_state.dart';

/// Chosen text language (ar, ur, en), shared by the Hadith home and reader.
const hadeethLangPrefKey = 'hadith.lang.hadeethenc';
const _scalePrefKey = 'hadith.fontScale.hadeethenc';

bool _has(String? s) => s != null && s.trim().isNotEmpty;

/// Records whose translation in the source data belongs to a different
/// hadith. That translation is not shown; the stored data is not changed.
const _knownMismatch = <String, Set<String>>{
  '64696': {'ur'},
};

const _labels = <String, Map<String, String>>{
  'en': {
    'translation': 'Translation',
    'grade': 'Authenticity (as given by the source)',
    'refs': 'Hadith References (حوالہ جات)',
    'extra': 'Additional information',
    'explanation': 'Explanation',
    'lessons': 'Benefits and lessons',
    'words': 'Word meanings',
    'variant': 'Arabic wording this translation follows',
    'collection': 'Source',
    'attribution': 'Source attribution (as supplied)',
    'number': 'Collection hadith number',
    'numberNA': 'Not available in verified data',
    'narrator': 'Narrator',
    'narratorNA': 'Not given as a separate field in the source data',
    'grader': 'Graded by',
    'graderNA': 'Not given as a separate field; see the grade text',
    'recordId': 'HadeethEnc record ID (internal, not a collection number)',
    'bib': 'Bibliography (as supplied by HadeethEnc)',
    'bibNote': 'This list does not give a hadith number in any collection.',
    'credit': 'Source: HadeethEnc.com. The text is shown as published, without changes.',
    'missing': 'No English translation is available for this hadith.',
    'mismatch': 'In the source data, the Urdu text attached to this hadith belongs to a different hadith, so it is not shown. See the English translation.',
  },
  'ur': {
    'translation': 'ترجمہ',
    'grade': 'درجۂ صحت (ماخذ کے مطابق)',
    'refs': 'حدیث کے حوالہ جات',
    'extra': 'اضافی معلومات',
    'explanation': 'وضاحت',
    'lessons': 'فوائد و اسباق',
    'words': 'مشکل الفاظ کے معانی',
    'variant': 'عربی الفاظ جن پر یہ ترجمہ مبنی ہے',
    'collection': 'ماخذ',
    'attribution': 'ماخذ کی نسبت (جیسا فراہم کیا گیا)',
    'number': 'مجموعے میں حدیث نمبر',
    'numberNA': 'تصدیق شدہ ڈیٹا میں دستیاب نہیں',
    'narrator': 'راوی',
    'narratorNA': 'ماخذ کے ڈیٹا میں الگ خانے کے طور پر موجود نہیں',
    'grader': 'درجہ بندی کرنے والا',
    'graderNA': 'الگ خانے میں موجود نہیں؛ درجے کا متن دیکھیں',
    'recordId': 'HadeethEnc ریکارڈ آئی ڈی (اندرونی، مجموعے کا نمبر نہیں)',
    'bib': 'فہرستِ کتب (جیسا HadeethEnc نے فراہم کیا)',
    'bibNote': 'اس فہرست سے کسی مجموعے میں حدیث نمبر معلوم نہیں ہوتا۔',
    'credit': 'ماخذ: HadeethEnc.com۔ متن جیسا شائع ہوا ویسا ہی دکھایا گیا ہے۔',
    'missing': 'اس حدیث کا اردو ترجمہ دستیاب نہیں۔',
    'mismatch': 'اس حدیث کے ساتھ ماخذ کے ڈیٹا میں کسی دوسری حدیث کا اردو متن لگا ہوا ہے، اس لیے اسے نہیں دکھایا گیا۔ انگریزی ترجمہ دیکھیں۔',
  },
  'ar': {
    'translation': 'الترجمة',
    'grade': 'درجة الحديث (كما أوردها المصدر)',
    'refs': 'مراجع الحديث',
    'extra': 'معلومات إضافية',
    'explanation': 'الشرح',
    'lessons': 'الفوائد',
    'words': 'معاني الكلمات',
    'variant': 'اللفظ العربي الذي بُنيت عليه الترجمة',
    'collection': 'المصدر',
    'attribution': 'عزو الحديث (كما ورد في المصدر)',
    'number': 'رقم الحديث في المجموعة',
    'numberNA': 'غير متوفر في البيانات الموثقة',
    'narrator': 'الراوي',
    'narratorNA': 'غير مذكور في حقل مستقل في بيانات المصدر',
    'grader': 'من حكم عليه',
    'graderNA': 'لم يرد في حقل مستقل؛ انظر نص الدرجة',
    'recordId': 'معرّف السجل في HadeethEnc (داخلي وليس رقم مجموعة)',
    'bib': 'قائمة المراجع (كما وردت في HadeethEnc)',
    'bibNote': 'هذه القائمة لا تحدد رقم الحديث في أي مجموعة.',
    'credit': 'المصدر: HadeethEnc.com. النص معروض كما نُشر دون تعديل.',
    'missing': 'لا توجد ترجمة لهذا الحديث.',
    'mismatch': 'النص الأردي المرتبط بهذا الحديث في بيانات المصدر يخص حديثًا آخر، لذلك لم يُعرض. راجع الترجمة الإنجليزية.',
  },
};

/// One hadith: the Arabic record, its grade, the chosen translation, then the
/// references and extras. Every text is shown exactly as stored. Nothing here
/// is generated, translated or guessed.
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
  final _scroll = ScrollController();
  double _scale = 1.0;
  HadeethRecord? _rec;
  HadithUserState? _user;
  bool _bookmarked = false;
  bool _busy = true;
  bool _error = false;
  String? _prev;
  String? _next;

  Map<String, String> get _l => _labels[_lang] ?? _labels['en']!;
  bool get _mismatch => _knownMismatch[_rec?.id]?.contains(_lang) ?? false;
  TextDirection get _dir =>
      _lang == 'en' ? TextDirection.ltr : TextDirection.rtl;

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final p = await SharedPreferences.getInstance();
      final l = p.getString(hadeethLangPrefKey);
      if (l != null && (l == 'ar' || l == 'ur' || l == 'en')) _lang = l;
      final sc = p.getDouble(_scalePrefKey);
      if (sc != null) _scale = sc.clamp(0.8, 1.8).toDouble();
    } catch (_) {
      // Preferences are optional; reading still works.
    }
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
      if (_scroll.hasClients) _scroll.jumpTo(0);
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

  Future<void> _setLang(String l) async {
    setState(() => _lang = l);
    try {
      await (await SharedPreferences.getInstance()).setString(
        hadeethLangPrefKey,
        l,
      );
    } catch (_) {}
  }

  Future<void> _setScale(double v) async {
    final n = v.clamp(0.8, 1.8).toDouble();
    setState(() => _scale = n);
    try {
      await (await SharedPreferences.getInstance()).setDouble(_scalePrefKey, n);
    } catch (_) {}
  }

  Future<void> _copy(HadeethRecord r, {bool share = false}) async {
    final l = _l;
    final b = StringBuffer();
    final arText = r.ar?.hadeeth;
    if (_has(arText)) b.writeln(arText);
    final arGrade = r.ar?.grade;
    if (_has(arGrade)) b.writeln('${l['grade']}: $arGrade');
    final t = _mismatch ? null : r.text(_lang);
    if (_lang != 'ar') {
      b.writeln();
      final tr = t?.hadeeth;
      b.writeln(_has(tr) ? tr : l['missing']);
    }
    final attribution = t?.attribution;
    if (_has(attribution)) b.writeln('${l['attribution']}: $attribution');
    b.writeln();
    b.writeln('${l['collection']}: ${widget.store.source}');
    b.writeln('${l['recordId']}: ${r.id}');
    b.writeln('${l['number']}: ${l['numberNA']}');
    b.writeln(l['credit']);
    final text = b.toString();
    if (share) {
      await SharePlus.instance.share(ShareParams(text: text));
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Copied with its source')));
  }

  TextStyle _arabic(double base, {double height = 2.0}) => TextStyle(
    fontFamily: hadithArabicFont,
    fontSize: base * _scale,
    height: height,
  );

  TextStyle _body(String lang) => switch (lang) {
    'en' => TextStyle(
      fontFamily: hadithEnglishFont,
      fontSize: 15 * _scale,
      height: 1.55,
    ),
    'ar' => _arabic(20),
    _ => TextStyle(
      fontFamily: hadithUrduFont,
      fontSize: 19 * _scale,
      height: 2.0,
    ),
  };

  Widget _heading(String s) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(
        top: NoorSpacing.lg,
        bottom: NoorSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s,
            textDirection: _dir,
            style: TextStyle(
              color: cs.primary,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
          const Divider(height: 8),
        ],
      ),
    );
  }

  Widget _label(String s) => Padding(
    padding: const EdgeInsets.only(top: NoorSpacing.md, bottom: 4),
    child: Text(
      s,
      textDirection: _dir,
      style: TextStyle(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Widget _text(String s, {TextStyle? style}) =>
      SelectableText(s, textDirection: _dir, style: style ?? _body(_lang));

  Widget _fact(
    String label,
    String value, {
    bool muted = false,
    TextDirection? dir,
    TextStyle? style,
  }) {
    final cs = Theme.of(context).colorScheme;
    final base =
        style ??
        _body(_lang).copyWith(
          fontSize: (_lang == 'en' ? 14.0 : 16.0) * _scale,
          height: _lang == 'en' ? 1.5 : 1.9,
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: NoorSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            textDirection: _dir,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: cs.onSurfaceVariant,
            ),
          ),
          SelectableText(
            value,
            textDirection: dir ?? _dir,
            style: muted ? base.copyWith(color: cs.onSurfaceVariant) : base,
          ),
        ],
      ),
    );
  }

  List<Widget> _arabicBlock(HadeethText? ar) {
    if (ar == null) return const [];
    final intro = ar.intro;
    final text = ar.hadeeth;
    final grade = ar.grade;
    return [
      if (_has(intro))
        SelectableText(
          intro!,
          textDirection: TextDirection.rtl,
          style: _arabic(22),
        ),
      if (_has(text))
        SelectableText(
          text!,
          textDirection: TextDirection.rtl,
          style: _arabic(25),
        ),
      if (_has(grade)) ...[
        const SizedBox(height: NoorSpacing.sm),
        _fact(
          _l['grade']!,
          grade!,
          dir: TextDirection.rtl,
          style: _arabic(17, height: 1.8),
        ),
      ],
    ];
  }

  List<Widget> _translationSection(HadeethText? t) {
    final l = _l;
    final title = t?.title;
    final intro = t?.intro;
    final text = t?.hadeeth;
    final grade = t?.grade;
    return [
      _heading(l['translation']!),
      if (_has(title))
        _text(
          title!,
          style: _body(_lang).copyWith(fontWeight: FontWeight.w800),
        ),
      if (_has(intro)) _text(intro!),
      if (_has(text)) _text(text!) else _text(l['missing']!),
      if (_has(grade)) _fact(l['grade']!, grade!),
    ];
  }

  List<Widget> _references(HadeethRecord r, HadeethText? t) {
    final l = _l;
    final source = widget.store.source;
    final attribution = t?.attribution;
    final lines = (r.reference ?? '')
        .split('\n')
        .where((x) => x.trim().isNotEmpty)
        .toList();
    return [
      _heading(l['refs']!),
      if (source.isNotEmpty) _fact(l['collection']!, source),
      if (_has(attribution)) _fact(l['attribution']!, attribution!),
      _fact(l['number']!, l['numberNA']!, muted: true),
      _fact(l['narrator']!, l['narratorNA']!, muted: true),
      _fact(l['grader']!, l['graderNA']!, muted: true),
      _fact(l['recordId']!, r.id),
      if (lines.isNotEmpty)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          title: Text(
            l['bib']!,
            textDirection: _dir,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          subtitle: Text(l['bibNote']!, textDirection: _dir),
          children: [
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: NoorSpacing.sm),
                child: SizedBox(
                  width: double.infinity,
                  child: SelectableText(
                    line,
                    textDirection: TextDirection.rtl,
                    style: _arabic(15, height: 1.8),
                  ),
                ),
              ),
          ],
        ),
    ];
  }

  List<Widget> _extras(HadeethText? t) {
    if (t == null) return const [];
    final hints = t.hints ?? const <String>[];
    final words = t.wordMeanings ?? const <HadeethWord>[];
    final variant = t.arabicVariant;
    final explanation = t.explanation;
    if (!_has(explanation) &&
        hints.isEmpty &&
        words.isEmpty &&
        !_has(variant)) {
      return const [];
    }
    final l = _l;
    return [
      _heading(l['extra']!),
      if (_has(explanation)) ...[
        _label(l['explanation']!),
        _text(explanation!),
      ],
      if (hints.isNotEmpty) ...[
        _label(l['lessons']!),
        for (final h in hints)
          Padding(padding: const EdgeInsets.only(bottom: 6), child: _text(h)),
      ],
      if (words.isNotEmpty) ...[
        _label(l['words']!),
        for (final w in words)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _text('${w.word}: ${w.meaning}'),
          ),
      ],
      if (_has(variant))
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(l['variant']!, textDirection: _dir),
          children: [
            SizedBox(
              width: double.infinity,
              child: SelectableText(
                variant!,
                textDirection: TextDirection.rtl,
                style: _arabic(22),
              ),
            ),
          ],
        ),
    ];
  }

  Widget _content(HadeethRecord r) {
    final t = _mismatch ? null : r.text(_lang);
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.all(NoorSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._arabicBlock(r.ar),
          const SizedBox(height: NoorSpacing.md),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'ar', label: Text('Arabic')),
              ButtonSegment(value: 'ur', label: Text('اردو')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {_lang},
            onSelectionChanged: (s) => unawaited(_setLang(s.first)),
          ),
          if (_lang != 'ar' && _mismatch) ...[
            _heading(_l['translation']!),
            _text(_l['mismatch']!),
          ] else if (_lang != 'ar')
            ..._translationSection(t),
          ..._references(r, t),
          ..._extras(t),
          const SizedBox(height: NoorSpacing.lg),
          Text(
            _l['credit']!,
            textDirection: _dir,
            style: TextStyle(
              fontSize: 12,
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
        title: const Text('Hadith'),
        actions: [
          IconButton(
            tooltip: 'Smaller text',
            onPressed: _scale <= 0.81
                ? null
                : () => unawaited(_setScale(_scale - 0.1)),
            icon: const Icon(Icons.text_decrease_rounded),
          ),
          IconButton(
            tooltip: 'Larger text',
            onPressed: _scale >= 1.79
                ? null
                : () => unawaited(_setScale(_scale + 0.1)),
            icon: const Icon(Icons.text_increase_rounded),
          ),
          IconButton(
            tooltip: 'Share with its source',
            onPressed: r == null
                ? null
                : () => unawaited(_copy(r, share: true)),
            icon: const Icon(Icons.share_rounded),
          ),
          IconButton(
            tooltip: 'Copy with its source',
            onPressed: r == null ? null : () => unawaited(_copy(r)),
            icon: const Icon(Icons.copy_rounded),
          ),
          IconButton(
            tooltip: _bookmarked ? 'Remove bookmark' : 'Bookmark',
            onPressed: _user == null || r == null
                ? null
                : () => unawaited(_toggle()),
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
