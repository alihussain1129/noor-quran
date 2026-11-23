import 'dart:convert';

import 'wallpaper_planner.dart';
import 'wallpaper_settings.dart';

/// One hadith text in one language, exactly as the source gave it.
class HadithText {
  const HadithText({
    required this.text,
    required this.grade,
    required this.attribution,
  });

  final String text;
  final String grade;
  final String attribution;
}

class HadithItem {
  const HadithItem({
    required this.id,
    required this.reference,
    this.book,
    this.ar,
    this.ur,
    this.en,
  });

  final String id;

  /// The source's own first reference line, unchanged.
  final String reference;
  final int? book;
  final HadithText? ar;
  final HadithText? ur;
  final HadithText? en;

  HadithText? translation(TranslationLang lang) =>
      lang == TranslationLang.urdu ? ur : en;
}

/// The bundled hadith file. Anything incomplete is dropped, never repaired.
/// While [termsChecked] is false, no hadith is offered at all.
class HadithLibrary {
  const HadithLibrary._(this.items, this.termsChecked, this.source);

  static const supportedVersion = 1;

  final List<HadithItem> items;
  final bool termsChecked;
  final String source;

  /// True when nothing has a translation in [lang] but Arabic exists.
  bool arabicOnlyFor(TranslationLang lang) =>
      pool(lang).isEmpty && arabicPool().isNotEmpty;

  /// The pool for [lang], or the Arabic pool when there are no translations.
  List<ContentRef> poolFor(TranslationLang lang) =>
      arabicOnlyFor(lang) ? arabicPool() : pool(lang);

  /// Builds a library from items already validated elsewhere (the verified
  /// Hadith database). Nothing is filtered or changed here.
  static HadithLibrary fromItems(
    List<HadithItem> items, {
    required bool termsChecked,
    required String source,
  }) => HadithLibrary._(items, termsChecked, source);

  /// Returns null if the file is not a valid hadith file.
  static HadithLibrary? parse(String raw) {
    try {
      final j = jsonDecode(raw);
      if (j is! Map || j['v'] != supportedVersion) return null;
      final list = j['items'];
      if (list is! List) return null;
      final items = <HadithItem>[];
      for (final e in list) {
        if (e is! Map) continue;
        final id = _rawString(e['id']);
        final ref = _rawString(e['reference']);
        if (id.trim().isEmpty || ref.trim().isEmpty) continue;
        final ur = _text(e['ur']);
        final en = _text(e['en']);
        final ar = _arabic(e['ar']);
        if (ur == null && en == null && ar == null) continue;
        final b = e['book'];
        items.add(
          HadithItem(
            id: id,
            reference: ref,
            book: b is int && b > 0 ? b : null,
            ar: ar,
            ur: ur,
            en: en,
          ),
        );
      }
      return HadithLibrary._(
        items,
        j['termsChecked'] == true,
        _rawString(j['source']),
      );
    } catch (_) {
      return null;
    }
  }

  /// Hadith that have a translation in [lang]. Empty until the terms of the
  /// source have been checked.
  List<ContentRef> pool(TranslationLang lang) {
    if (!termsChecked) return const [];
    return [
      for (final i in items)
        if (i.translation(lang) != null) ContentRef(ContentKind.hadith, i.id),
    ];
  }

  /// Hadith that have original Arabic text. Empty until the terms of the
  /// source have been checked.
  List<ContentRef> arabicPool() {
    if (!termsChecked) return const [];
    return [
      for (final i in items)
        if (i.ar != null) ContentRef(ContentKind.hadith, i.id),
    ];
  }

  HadithItem? byId(String id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }
}

String _rawString(Object? v) => v is String ? v : (v is num ? '$v' : '');

/// Arabic text: the text is required. Grade and attribution are kept when the
/// source gives them and left empty when it does not. Never invented.
HadithText? _arabic(Object? v) {
  if (v is! Map) return null;
  final t = _rawString(v['text']);
  if (t.trim().isEmpty) return null;
  return HadithText(
    text: t,
    grade: _rawString(v['grade']),
    attribution: _rawString(v['attribution']),
  );
}

HadithText? _text(Object? v) {
  if (v is! Map) return null;

  // Keep source-provided values unchanged. Trimming is only for validation.
  final t = _rawString(v['text']);
  final g = _rawString(v['grade']);
  final a = _rawString(v['attribution']);

  if (t.trim().isEmpty || g.trim().isEmpty || a.trim().isEmpty) {
    return null;
  }
  return HadithText(text: t, grade: g, attribution: a);
}
