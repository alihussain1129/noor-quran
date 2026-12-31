import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/reader_settings.dart';
import 'package:noor/features/quran/data/reading_position.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> _prefs(Map<String, Object> initial) async {
  SharedPreferences.setMockInitialValues(initial);
  return SharedPreferences.getInstance();
}

ProviderContainer _container(SharedPreferences prefs) {
  final c = ProviderContainer(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('reader settings', () {
    test('defaults', () async {
      final c = _container(await _prefs({}));
      final s = c.read(readerSettingsProvider);
      expect(s.arabicSize, ReaderSettings.defaultArabicSize);
      expect(s.lineHeight, ReaderSettings.defaultLineHeight);
      expect(s.mode, ReadingMode.continuous);
      expect(s.wordHighlightEnabled, isTrue);
      expect(s.urduFont, UrduReaderFont.nastaliq);
      expect(s.englishFont, EnglishReaderFont.manrope);
      expect(s.urduFont, UrduReaderFont.nastaliq);
      expect(s.englishFont, EnglishReaderFont.manrope);
    });

    test(
      'out-of-range stored values are clamped, bad mode falls back',
      () async {
        final c = _container(
          await _prefs({
            'reader.arabic_size': 500.0,
            'reader.line_height': 0.1,
            'reader.mode': 9,
          }),
        );
        final s = c.read(readerSettingsProvider);
        expect(s.arabicSize, ReaderSettings.maxArabicSize);
        expect(s.lineHeight, ReaderSettings.minLineHeight);
        expect(s.mode, ReadingMode.continuous);
      },
    );

    test('invalid stored font selections fall back safely', () async {
      final c = _container(await _prefs({'reader.urdu_font': 99, 'reader.english_font': -1}));
      final s = c.read(readerSettingsProvider);
      expect(s.urduFont, UrduReaderFont.nastaliq);
      expect(s.englishFont, EnglishReaderFont.manrope);
    });

    test('invalid stored font selections fall back safely', () async {
      final c = _container(await _prefs({'reader.urdu_font': 99, 'reader.english_font': -1}));
      final s = c.read(readerSettingsProvider);
      expect(s.urduFont, UrduReaderFont.nastaliq);
      expect(s.englishFont, EnglishReaderFont.manrope);
    });

    test('changes persist across a new container', () async {
      final prefs = await _prefs({});
      final c1 = _container(prefs);
      await c1.read(readerSettingsProvider.notifier).setArabicSize(32);
      await c1.read(readerSettingsProvider.notifier).setLineHeight(2.4);
      await c1
          .read(readerSettingsProvider.notifier)
          .setMode(ReadingMode.ayahByAyah);
      await c1
          .read(readerSettingsProvider.notifier)
          .setWordHighlightEnabled(false);
      await c1.read(readerSettingsProvider.notifier).setUrduFont(UrduReaderFont.naskh);
      await c1.read(readerSettingsProvider.notifier).setEnglishFont(EnglishReaderFont.system);
      final s = _container(prefs).read(readerSettingsProvider);
      expect(s.arabicSize, 32);
      expect(s.lineHeight, 2.4);
      expect(s.mode, ReadingMode.ayahByAyah);
      expect(s.wordHighlightEnabled, isFalse);
      expect(s.urduFont, UrduReaderFont.naskh);
      expect(s.englishFont, EnglishReaderFont.system);
      expect(s.urduFont, UrduReaderFont.naskh);
      expect(s.englishFont, EnglishReaderFont.system);
    });
  });

  group('last read position', () {
    test('null when nothing saved', () async {
      expect(_container(await _prefs({})).read(lastReadProvider), isNull);
    });

    test('saved position survives a new container', () async {
      final prefs = await _prefs({});
      await _container(prefs).read(lastReadProvider.notifier).save(2, 255);
      expect(
        _container(prefs).read(lastReadProvider),
        const ReadingPosition(2, 255),
      );
    });

    test('invalid positions are ignored', () async {
      final prefs = await _prefs({});
      final c = _container(prefs);
      final n = c.read(lastReadProvider.notifier);
      await n.save(0, 1);
      await n.save(115, 1);
      await n.save(2, 0);
      expect(c.read(lastReadProvider), isNull);
    });

    test('invalid stored values read back as null', () async {
      final c = _container(
        await _prefs({'lastread.surah': 200, 'lastread.ayah': 3}),
      );
      expect(c.read(lastReadProvider), isNull);
    });
  });
}
