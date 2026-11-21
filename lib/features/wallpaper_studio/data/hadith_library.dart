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
    this.ar,
    this.ur,
    this.en,
  });

  final String id;

  /// The source's own first reference line, unchanged.
  final String reference;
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
        final id = _s(e['id']);
        final ref = _s(e['reference']);
        if (id.isEmpty || ref.isEmpty) continue;
        final ur = _text(e['ur']);
        final en = _text(e['en']);
        if (ur == null && en == null) continue;
        items.add(
          HadithItem(
            id: id,
            reference: ref,
            ar: _text(e['ar']),
            ur: ur,
            en: en,
          ),
        );
      }
      return HadithLibrary._(items, j['termsChecked'] == true, _s(j['source']));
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

  HadithItem? byId(String id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }
}

String _s(Object? v) => v is String ? v.trim() : (v is num ? '$v' : '');

HadithText? _text(Object? v) {
  if (v is! Map) return null;
  final t = _s(v['text']);
  final g = _s(v['grade']);
  final a = _s(v['attribution']);
  if (t.isEmpty || g.isEmpty || a.isEmpty) return null;
  return HadithText(text: t, grade: g, attribution: a);
}
