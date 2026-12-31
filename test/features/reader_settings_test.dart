import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/reader_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container([Map<String, Object>? initial]) async {
  SharedPreferences.setMockInitialValues(initial ?? {});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('reader font defaults preserve the existing reading appearance', () async {
    final container = await _container();
    final settings = container.read(readerSettingsProvider);

    expect(settings.urduFont, UrduReaderFont.nastaliq);
    expect(settings.englishFont, EnglishReaderFont.manrope);
  });

  test('Urdu and English font selections persist across app restarts', () async {
    final container = await _container();
    final notifier = container.read(readerSettingsProvider.notifier);

    await notifier.setUrduFont(UrduReaderFont.naskh);
    await notifier.setEnglishFont(EnglishReaderFont.system);

    final prefs = container.read(sharedPrefsProvider);
    final restarted = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(restarted.dispose);

    final restored = restarted.read(readerSettingsProvider);
    expect(restored.urduFont, UrduReaderFont.naskh);
    expect(restored.englishFont, EnglishReaderFont.system);
  });

  test('unknown stored font indexes fall back to supported defaults', () async {
    final container = await _container({
      'reader.urdu_font': 99,
      'reader.english_font': -1,
    });
    final settings = container.read(readerSettingsProvider);

    expect(settings.urduFont, UrduReaderFont.nastaliq);
    expect(settings.englishFont, EnglishReaderFont.manrope);
  });
}
