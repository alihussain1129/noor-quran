import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/hadith_library.dart';
import 'package:noor/features/wallpaper_studio/data/hadith_wallpaper_snapshot.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';

HadithLibrary _lib() => HadithLibrary.fromItems(
  [
    const HadithItem(
      id: '1',
      reference: 'Sahih al-Bukhari 1',
      book: 1,
      ar: HadithText(text: ' a ', grade: '', attribution: ''),
    ),
  ],
  termsChecked: true,
  source: 'test',
);

void main() {
  test('Arabic-only library uses the Arabic pool', () {
    final l = _lib();
    expect(l.arabicOnlyFor(TranslationLang.urdu), isTrue);
    expect(l.poolFor(TranslationLang.urdu).map((c) => c.id), ['1']);
  });

  test(
    'translation requested but missing: Arabic is shown, text unchanged',
    () {
      final c = hadithContentFromLibrary(
        library: _lib(),
        id: '1',
        lang: TranslationLang.urdu,
        showArabic: false,
        showTranslation: true,
        arabicFallback: true,
      )!;
      expect(c['arabic'], ' a ');
      expect(c['translation'], isNull);
      expect(c['grade'], '');
      expect(c['reference'], 'Sahih al-Bukhari 1');
    },
  );

  test('without the fallback flag the old strict behaviour stays', () {
    expect(
      hadithContentFromLibrary(
        library: _lib(),
        id: '1',
        lang: TranslationLang.urdu,
        showArabic: false,
        showTranslation: true,
      ),
      isNull,
    );
  });
}
