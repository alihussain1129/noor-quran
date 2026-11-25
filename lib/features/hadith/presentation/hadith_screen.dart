import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../wallpaper_studio/data/hadith_layer.dart'
    show hadithArabicFont, hadithEnglishFont, hadithUrduFont;
import '../../wallpaper_studio/data/hadith_library.dart';
import '../../wallpaper_studio/data/hadith_source.dart';
import '../data/hadith_providers.dart';
import '../data/hadeeth_providers.dart';
import 'hadeeth_home_screen.dart';
import 'hadeeth_install_panel.dart';
import 'hadith_home_screen.dart';
import '../../wallpaper_studio/data/wallpaper_settings.dart'
    show TranslationLang;

class _Strings {
  const _Strings({
    required this.empty,
    required this.unconfirmed,
    required this.search,
    required this.noMatch,
    required this.grade,
    required this.source,
    required this.urdu,
    required this.english,
    required this.arabic,
  });

  final String empty;
  final String unconfirmed;
  final String search;
  final String noMatch;
  final String grade;
  final String source;
  final String urdu;
  final String english;
  final String arabic;
}

const _en = _Strings(
  empty:
      'No hadith file is installed yet. Hadith appear here only from a '
      'licensed source whose terms have been checked.',
  unconfirmed:
      'A hadith file is installed, but its terms have not been confirmed, '
      'so no hadith is shown.',
  search: 'Search',
  noMatch: 'No hadith match your search.',
  grade: 'Grade',
  source: 'Source',
  urdu: 'Urdu',
  english: 'English',
  arabic: 'Arabic',
);

const _ur = _Strings(
  empty:
      'ابھی کوئی حدیث فائل انسٹال نہیں ہے۔ احادیث صرف ایسے لائسنس یافتہ ماخذ '
      'سے دکھائی جاتی ہیں جس کی شرائط جانچ لی گئی ہوں۔',
  unconfirmed:
      'حدیث فائل انسٹال ہے مگر اس کی شرائط کی تصدیق نہیں ہوئی، اس لیے کوئی '
      'حدیث نہیں دکھائی جا رہی۔',
  search: 'تلاش',
  noMatch: 'تلاش سے کوئی حدیث نہیں ملی۔',
  grade: 'درجہ',
  source: 'ماخذ',
  urdu: 'اردو',
  english: 'انگریزی',
  arabic: 'عربی',
);

const _ar = _Strings(
  empty:
      'لم يتم تثبيت ملف أحاديث بعد. تظهر الأحاديث هنا فقط من مصدر مرخّص '
      'تم التحقق من شروطه.',
  unconfirmed:
      'ملف الأحاديث مثبّت لكن لم يتم تأكيد شروطه، لذلك لا تظهر أي أحاديث.',
  search: 'بحث',
  noMatch: 'لا توجد أحاديث مطابقة للبحث.',
  grade: 'الدرجة',
  source: 'المصدر',
  urdu: 'الأردية',
  english: 'الإنجليزية',
  arabic: 'العربية',
);

_Strings _stringsFor(String code) => switch (code) {
  'ur' => _ur,
  'ar' => _ar,
  _ => _en,
};

class HadithScreen extends ConsumerStatefulWidget {
  const HadithScreen({super.key});

  @override
  ConsumerState<HadithScreen> createState() => _HadithScreenState();
}

class _HadithScreenState extends ConsumerState<HadithScreen> {
  TranslationLang? _lang;
  bool _showArabic = true;
  String _query = '';

  Widget _note(String text, {bool install = false}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(NoorSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (install) const HadeethInstallPanel(),
        ],
      ),
    ),
  );

  List<HadithItem> _filter(List<HadithItem> items, TranslationLang lang) {
    final q = _query.trim().toLowerCase();
    return [
      for (final i in items)
        if ((i.translation(lang) != null || (_showArabic && i.ar != null)) &&
            (q.isEmpty ||
                i.reference.toLowerCase().contains(q) ||
                (i.translation(lang)?.text.toLowerCase().contains(q) ??
                    false) ||
                (i.ar?.text.contains(q) ?? false)))
          i,
    ];
  }

  Widget _card(HadithItem item, TranslationLang lang, _Strings t) {
    final cs = Theme.of(context).colorScheme;
    final urdu = lang == TranslationLang.urdu;
    final tr = item.translation(lang);
    final ar = _showArabic ? item.ar : null;
    final meta = tr ?? ar;
    return Card(
      margin: const EdgeInsets.only(bottom: NoorSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(NoorSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (ar != null)
              Text(
                ar.text,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: hadithArabicFont,
                  fontSize: 22,
                  height: 1.9,
                ),
              ),
            if (ar != null && tr != null)
              const SizedBox(height: NoorSpacing.sm),
            if (tr != null)
              Text(
                tr.text,
                textDirection: urdu ? TextDirection.rtl : TextDirection.ltr,
                style: TextStyle(
                  fontFamily: urdu ? hadithUrduFont : hadithEnglishFont,
                  fontSize: urdu ? 18 : 15,
                  height: urdu ? 2.0 : 1.5,
                ),
              ),
            const SizedBox(height: NoorSpacing.sm),
            Text(
              item.reference,
              style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800),
            ),
            if (meta != null && meta.grade.trim().isNotEmpty)
              Text(
                '${t.grade}: ${meta.grade}',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            if (meta != null && meta.attribution.trim().isNotEmpty)
              Text(
                '${t.source}: ${meta.attribution}',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final code = Localizations.localeOf(context).languageCode;
    final t = _stringsFor(code);
    final lang =
        _lang ??
        (code == 'ur' ? TranslationLang.urdu : TranslationLang.english);
    final library = ref.watch(hadithLibraryProvider);
    final hadeeth = ref
        .watch(hadeethStoreProvider)
        .when(data: (v) => v, loading: () => null, error: (_, _) => null);
    if (hadeeth != null) {
      final bukhari = ref
          .watch(hadithStoreProvider)
          .when(data: (s) => s, loading: () => null, error: (_, _) => null);
      return HadeethHomeScreen(store: hadeeth, bukhari: bukhari);
    }
    if (ref.watch(hadeethStoreProvider).isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final store = ref
        .watch(hadithStoreProvider)
        .when(data: (s) => s, loading: () => null, error: (_, _) => null);
    if (store != null && store.termsConfirmed) {
      return HadithHomeScreen(store: store);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l.itemHadith,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      body: library.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _note(t.empty, install: true),
        data: (lib) {
          if (lib == null) {
            return _note(t.empty, install: true);
          }
          if (!lib.termsChecked) {
            return _note(t.unconfirmed);
          }
          final items = _filter(lib.items, lang);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  NoorSpacing.md,
                  NoorSpacing.md,
                  NoorSpacing.md,
                  NoorSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search_rounded),
                        hintText: t.search,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                    const SizedBox(height: NoorSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: SegmentedButton<TranslationLang>(
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment(
                                value: TranslationLang.urdu,
                                label: Text(t.urdu),
                              ),
                              ButtonSegment(
                                value: TranslationLang.english,
                                label: Text(t.english),
                              ),
                            ],
                            selected: {lang},
                            onSelectionChanged: (s) =>
                                setState(() => _lang = s.first),
                          ),
                        ),
                        const SizedBox(width: NoorSpacing.sm),
                        FilterChip(
                          label: Text(t.arabic),
                          selected: _showArabic,
                          onSelected: (v) => setState(() => _showArabic = v),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? _note(t.noMatch)
                    : ListView.builder(
                        padding: const EdgeInsets.all(NoorSpacing.md),
                        itemCount: items.length,
                        itemBuilder: (context, i) => _card(items[i], lang, t),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
