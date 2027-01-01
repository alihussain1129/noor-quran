import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/reading_position.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(preferences)],
    );
  });

  tearDown(() {
    container.dispose();
  });

  test('records unique reading positions with the newest first', () async {
    final lastRead = container.read(lastReadProvider.notifier);

    await lastRead.save(2, 1);
    await lastRead.save(2, 2);
    await lastRead.save(2, 2);

    final history = container.read(readingHistoryProvider);
    expect(
      history.map((entry) => (entry.surah, entry.ayah)).toList(),
      [(2, 2), (2, 1)],
    );
    expect(history.first.visitedAt, greaterThan(0));
  });

  test('persists reading history between provider containers', () async {
    await container.read(lastReadProvider.notifier).save(36, 12);
    final restored = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(preferences)],
    );
    addTearDown(restored.dispose);

    final history = restored.read(readingHistoryProvider);
    expect(history.single.surah, 36);
    expect(history.single.ayah, 12);
  });

  test('rejects Ayah numbers outside the selected Surah', () async {
    final lastRead = container.read(lastReadProvider.notifier);

    await lastRead.save(2, 287);

    expect(container.read(lastReadProvider), isNull);
    expect(container.read(readingHistoryProvider), isEmpty);
  });

  test('clearing history does not clear the current reading position', () async {
    await container.read(lastReadProvider.notifier).save(18, 10);

    await container.read(readingHistoryProvider.notifier).clear();

    expect(container.read(readingHistoryProvider), isEmpty);
    expect(container.read(lastReadProvider), const ReadingPosition(18, 10));
    expect(preferences.getInt('lastread.surah'), 18);
    expect(preferences.getInt('lastread.ayah'), 10);
  });

  test('keeps the most recent thirty reading positions', () async {
    final lastRead = container.read(lastReadProvider.notifier);

    for (var ayah = 1; ayah <= 40; ayah++) {
      await lastRead.save(2, ayah);
    }

    final history = container.read(readingHistoryProvider);
    expect(history, hasLength(30));
    expect(history.first.ayah, 40);
    expect(history.last.ayah, 11);
  });
}
