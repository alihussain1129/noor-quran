import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_colors.dart';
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
  List<_Related> _related = const [];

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
      List<_Related> rel = const [];
      try {
        rel = await widget.store.relatedSahih(id);
      } catch (_) {
        // Related hadith are optional; reading still works.
      }
      try {
        await _user?.setLastRead(id);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _rec = r;
        _prev = adj.prev;
        _next = adj.next;
        _related = rel;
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

  Widget _card({
    IconData? icon,
    String? title,
    required List<Widget> children,
    bool tint = true,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: NoorSpacing.md),
      padding: const EdgeInsets.all(NoorSpacing.md),
      decoration: BoxDecoration(
        color: tint
            ? cs.primary.withValues(alpha: 0.06)
            : (Theme.of(context).cardTheme.color ?? cs.surface),
        borderRadius: BorderRadius.circular(NoorRadius.card - 8),
        border: Border.all(color: cs.outline.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: NoorSpacing.sm),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: cs.primary),
                    const SizedBox(width: NoorSpacing.sm),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      textDirection: _dir,
                      style: TextStyle(
                        color: cs.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ...children,
        ],
      ),
    );
  }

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

  /// The source's own grade, word for word. Colour only marks the two exact
  /// words صحيح and حسن; any other wording keeps a neutral pill.
  Widget _gradeLine(String grade) {
    final cs = Theme.of(context).colorScheme;
    final t = grade.trim();
    if (t.length > 24 || t.contains('\n')) {
      return _fact(
        _l['grade']!,
        grade,
        dir: TextDirection.rtl,
        style: _arabic(17, height: 1.8),
      );
    }
    final tone = t == 'صحيح'
        ? cs.primary.withValues(alpha: 0.18)
        : t == 'حسن'
        ? cs.secondary.withValues(alpha: 0.22)
        : cs.outline.withValues(alpha: 0.15);
    return Padding(
      padding: const EdgeInsets.only(top: NoorSpacing.sm),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: NoorSpacing.sm,
        runSpacing: NoorSpacing.xs,
        children: [
          Text(
            _l['grade']!,
            textDirection: _dir,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: cs.onSurfaceVariant,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            decoration: BoxDecoration(
              color: tone,
              borderRadius: BorderRadius.circular(NoorRadius.chip + 6),
            ),
            child: SelectableText(
              t,
              textDirection: TextDirection.rtl,
              style: _arabic(15, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _arabicCard(HadeethText? ar) {
    final cs = Theme.of(context).colorScheme;
    final intro = ar?.intro;
    final text = ar?.hadeeth;
    final grade = ar?.grade;
    return _card(
      tint: false,
      children: [
        if (_has(intro))
          SelectableText(
            intro!,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: _arabic(21).copyWith(color: cs.primary),
          ),
        if (_has(text))
          SelectableText(
            text!,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: _arabic(25),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: NoorSpacing.sm),
          child: Row(
            children: [
              Expanded(child: Divider(color: cs.secondary)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.sm),
                child: Icon(
                  Icons.local_florist_outlined,
                  size: 18,
                  color: cs.secondary,
                ),
              ),
              Expanded(child: Divider(color: cs.secondary)),
            ],
          ),
        ),
        if (_has(grade)) _gradeLine(grade!),
      ],
    );
  }

  Widget _translationCard(HadeethText? t) {
    final l = _l;
    final title = t?.title;
    final intro = t?.intro;
    final text = t?.hadeeth;
    final grade = t?.grade;
    return _card(
      icon: Icons.translate_rounded,
      title: l['translation'],
      tint: false,
      children: [
        if (_has(title))
          _text(
            title!,
            style: _body(_lang).copyWith(fontWeight: FontWeight.w800),
          ),
        if (_has(intro)) _text(intro!),
        if (_has(text)) _text(text!) else _text(l['missing']!),
        if (_has(grade)) ...[
          const SizedBox(height: NoorSpacing.sm),
          _fact(l['grade']!, grade!),
        ],
      ],
    );
  }

  Widget _referencesCard(HadeethRecord r, HadeethText? t) {
    final l = _l;
    final cs = Theme.of(context).colorScheme;
    final source = widget.store.source;
    final attribution = t?.attribution;
    final lines = (r.reference ?? '')
        .split('\n')
        .where((x) => x.trim().isNotEmpty)
        .toList();
    return _card(
      icon: Icons.menu_book_rounded,
      title: l['refs'],
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CircleAvatar(
              radius: 12,
              backgroundColor: NoorColors.deepGreen,
              child: Text(
                '1',
                style: TextStyle(
                  color: NoorColors.ivory,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: NoorSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (source.isNotEmpty) _fact(l['collection']!, source),
                  if (_has(attribution)) _fact(l['attribution']!, attribution!),
                  _fact(l['number']!, l['numberNA']!, muted: true),
                  _fact(l['narrator']!, l['narratorNA']!, muted: true),
                  _fact(l['grader']!, l['graderNA']!, muted: true),
                  _fact(l['recordId']!, r.id),
                ],
              ),
            ),
          ],
        ),
        if (lines.isNotEmpty) ...[
          Divider(color: cs.outline.withValues(alpha: 0.6)),
          Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              title: Text(
                l['bib']!,
                textDirection: _dir,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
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
          ),
        ],
      ],
    );
  }

  List<Widget> _extraCards(HadeethText? t) {
    if (t == null) return const [];
    final l = _l;
    final cs = Theme.of(context).colorScheme;
    final hints = t.hints ?? const <String>[];
    final words = t.wordMeanings ?? const <HadeethWord>[];
    final variant = t.arabicVariant;
    final explanation = t.explanation;
    return [
      if (_has(explanation))
        _card(
          icon: Icons.auto_stories_rounded,
          title: l['explanation'],
          children: [_text(explanation!)],
        ),
      if (hints.isNotEmpty)
        _card(
          icon: Icons.star_rounded,
          title: l['lessons'],
          children: [
            for (final h in hints)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 10, right: 10),
                      child: Icon(Icons.circle, size: 7, color: cs.primary),
                    ),
                    Expanded(child: _text(h)),
                  ],
                ),
              ),
          ],
        ),
      if (words.isNotEmpty)
        _card(
          icon: Icons.spellcheck_rounded,
          title: l['words'],
          children: [
            for (final w in words)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _text('${w.word}: ${w.meaning}'),
              ),
          ],
        ),
      if (_has(variant))
        _card(
          tint: false,
          children: [
            Material(
              type: MaterialType.transparency,
              child: ExpansionTile(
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
            ),
          ],
        ),
    ];
  }

  /// Thin gold border and corner curls, painted in code (no assets).
  Widget _ornamented(Widget child) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      foregroundPainter: _OrnamentPainter(
        color: cs.secondary,
        top: NoorSpacing.md,
      ),
      child: child,
    );
  }

  /// Only hadith whose Arabic grade is exactly Sahih in the source data and
  /// that carry a source attribution. Shares a HadeethEnc section with the
  /// current hadith, which is a real but coarse topic signal.
  Widget _relatedCard() {
    final cs = Theme.of(context).colorScheme;
    return _card(
      icon: Icons.verified_outlined,
      title: 'Related Authentic Hadiths (متعلقہ صحیح احادیث)',
      children: [
        if (_related.isEmpty)
          _text('No verified Sahih related Hadiths available.')
        else
          for (final x in _related)
            Padding(
              padding: const EdgeInsets.only(bottom: NoorSpacing.sm),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(NoorRadius.chip),
                  onTap: () => unawaited(
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => HadeethReaderScreen(
                          store: widget.store,
                          id: x.id,
                          lang: _lang,
                        ),
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(NoorSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          x.ar,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.rtl,
                          style: _arabic(18, height: 1.8),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Grade as given by HadeethEnc: صحيح',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: cs.primary,
                          ),
                        ),
                        Text(
                          'Attribution: ${x.attribution}',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Widget _content(HadeethRecord r) {
    final cs = Theme.of(context).colorScheme;
    final t = _mismatch ? null : r.text(_lang);
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.all(NoorSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<String>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: cs.primary,
              selectedForegroundColor: cs.onPrimary,
            ),
            segments: const [
              ButtonSegment(value: 'ar', label: Text('Arabic')),
              ButtonSegment(value: 'ur', label: Text('اردو')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {_lang},
            onSelectionChanged: (s) => unawaited(_setLang(s.first)),
          ),
          _ornamented(_arabicCard(r.ar)),
          if (_lang != 'ar' && _mismatch)
            _card(
              icon: Icons.translate_rounded,
              title: _l['translation'],
              children: [_text(_l['mismatch']!)],
            )
          else if (_lang != 'ar')
            _translationCard(t),
          _referencesCard(r, t),
          ..._extraCards(t),
          _relatedCard(),
          const SizedBox(height: NoorSpacing.md),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = _rec;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: NoorColors.deepGreen,
        foregroundColor: NoorColors.ivory,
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NoorSpacing.md,
                NoorSpacing.sm,
                NoorSpacing.md,
                NoorSpacing.xs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: _prev == null || _busy
                          ? null
                          : () => _load(_prev!),
                      icon: const Icon(Icons.chevron_left_rounded),
                      label: const Text('Previous'),
                    ),
                  ),
                  const SizedBox(width: NoorSpacing.sm),
                  Expanded(
                    child: Tooltip(
                      message: _bookmarked ? 'Remove bookmark' : 'Bookmark',
                      child: FilledButton.icon(
                        onPressed: _user == null || r == null
                            ? null
                            : () => unawaited(_toggle()),
                        icon: Icon(
                          _bookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_outline_rounded,
                        ),
                        label: Text(_bookmarked ? 'Saved' : 'Bookmark'),
                      ),
                    ),
                  ),
                  const SizedBox(width: NoorSpacing.sm),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: _next == null || _busy
                          ? null
                          : () => _load(_next!),
                      icon: const Icon(Icons.chevron_right_rounded),
                      label: const Text('Next'),
                      iconAlignment: IconAlignment.end,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NoorSpacing.md,
                0,
                NoorSpacing.md,
                NoorSpacing.xs,
              ),
              child: Text(
                _l['credit']!,
                textAlign: TextAlign.center,
                textDirection: _dir,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _Related = ({String id, String ar, String attribution});

class _OrnamentPainter extends CustomPainter {
  const _OrnamentPainter({required this.color, required this.top});
  final Color color;
  final double top;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 5.0;
    final rect = Rect.fromLTRB(
      inset,
      top + inset,
      size.width - inset,
      size.height - inset,
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color.withValues(alpha: 0.85);
    final dot = Paint()
      ..style = PaintingStyle.fill
      ..color = color;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(14)),
      line,
    );
    void corner(Offset o, double sx, double sy) {
      canvas
        ..save()
        ..translate(o.dx, o.dy)
        ..scale(sx, sy)
        ..drawArc(
          const Rect.fromLTWH(5, 5, 22, 22),
          math.pi,
          math.pi / 2,
          false,
          line,
        )
        ..drawArc(
          const Rect.fromLTWH(5, 5, 34, 34),
          math.pi,
          math.pi / 2,
          false,
          line,
        )
        ..drawCircle(const Offset(16, 16), 1.6, dot)
        ..restore();
    }

    corner(rect.topLeft, 1, 1);
    corner(rect.topRight, -1, 1);
    corner(rect.bottomLeft, 1, -1);
    corner(rect.bottomRight, -1, -1);
  }

  @override
  bool shouldRepaint(_OrnamentPainter old) =>
      old.color != color || old.top != top;
}
