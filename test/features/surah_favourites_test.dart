import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/surah_favourites.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container(Map<String, Object> initial) async {
  SharedPreferences.setMockInitialValues(initial);
  final p = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPrefsProvider.overrideWithValue(p)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('toggle adds, removes, and persists across a new container', () async {
    final c = await _container({});
    expect(c.read(favouriteSurahsProvider), isEmpty);

    await c.read(favouriteSurahsProvider.notifier).toggle(18);
    await c.read(favouriteSurahsProvider.notifier).toggle(36);
    expect(c.read(favouriteSurahsProvider), {18, 36});

    final p = await SharedPreferences.getInstance();
    final c2 = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(p)],
    );
    addTearDown(c2.dispose);
    expect(c2.read(favouriteSurahsProvider), {18, 36});

    await c2.read(favouriteSurahsProvider.notifier).toggle(18);
    expect(c2.read(favouriteSurahsProvider), {36});
  });

  test('out-of-range surah numbers are ignored', () async {
    final c = await _container({});
    await c.read(favouriteSurahsProvider.notifier).toggle(0);
    await c.read(favouriteSurahsProvider.notifier).toggle(115);
    expect(c.read(favouriteSurahsProvider), isEmpty);
  });

  test('corrupt stored values are dropped on load', () async {
    final c = await _container({
      'quran.favourite_surahs': ['5', 'abc', '999', '0', '12'],
    });
    expect(c.read(favouriteSurahsProvider), {5, 12});
  });
}
