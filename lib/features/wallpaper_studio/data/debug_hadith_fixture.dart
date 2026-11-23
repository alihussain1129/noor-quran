import 'hadith_wallpaper_snapshot.dart';

/// Debug builds only. Clearly synthetic: not a real hadith, no religious
/// source. It is never part of the hadith library or its data.
const debugHadithArabic = 'هذا نص تجريبي للاختبار فقط';
const debugHadithEnglish =
    'Synthetic debug text. This is not a real hadith and has no religious source.';
const debugHadithReference = 'DEBUG FIXTURE';
const debugHadithGrade = 'Synthetic test, not graded';
const debugHadithAttribution = 'Debug build only';

Map<String, Object?> debugHadithFixture() => {
  'v': hadithContentVersion,
  'kind': 'hadith',
  'id': 'debug-fixture',
  'arabic': debugHadithArabic,
  'translation': debugHadithEnglish,
  'translationLang': 'english',
  'reference': debugHadithReference,
  'grade': debugHadithGrade,
  'attribution': debugHadithAttribution,
};
