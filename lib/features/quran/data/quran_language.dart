/// Shared language-code normalization for Quran translations and Tafseer.
///
/// Content packs may use ISO language codes, BCP-47 regional tags, or common
/// language names. Normalize only for presentation decisions; never rewrite
/// the source metadata or any installed religious text.
String _primaryLanguage(String language) =>
    language.trim().toLowerCase().replaceAll('_', '-').split('-').first;

bool isUrduLanguage(String language) {
  final value = language.trim().toLowerCase();
  return _primaryLanguage(value) == 'ur' ||
      value == 'urdu' ||
      value.startsWith('urdu-');
}

bool isArabicLanguage(String language) =>
    _primaryLanguage(language) == 'ar';

bool isEnglishLanguage(String language) {
  final value = language.trim().toLowerCase();
  return _primaryLanguage(value) == 'en' ||
      _primaryLanguage(value) == 'eng' ||
      value == 'english' ||
      value.startsWith('english-');
}

/// RTL direction for language-only Tafseer pack metadata.
bool isRightToLeftLanguage(String language) {
  const rtlLanguages = {
    'ar',
    'arc',
    'dv',
    'fa',
    'he',
    'khw',
    'ks',
    'ku',
    'ps',
    'sd',
    'ug',
    'ur',
    'yi',
  };
  return rtlLanguages.contains(_primaryLanguage(language));
}
