import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/features/quran/data/bookmark_providers.dart';
import 'package:noor/features/quran/data/bookmark_repository.dart';
import 'package:noor/features/quran/presentation/bookmarks_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<BookmarkRepository> _repo() async {
  sqfliteFfiInit();
  final db = await AppDatabase.open(
    factory: databaseFactoryFfi,
    path: inMemoryDatabasePath,
  );
  addTearDown(db.close);
  return BookmarkRepository(db);
}

void main() {
  group('bookmark repository', () {
    test('adds, lists newest first, and removes', () async {
      final r = await _repo();
      await r.add(2, 255);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await r.add(1, 1);
      var all = await r.all();
      expect(all.map((b) => '${b.surah}:${b.ayah}'), ['1:1', '2:255']);
      await r.remove(1, 1);
      all = await r.all();
      expect(all.map((b) => '${b.surah}:${b.ayah}'), ['2:255']);
    });

    test('adding the same ayah twice keeps one bookmark', () async {
      final r = await _repo();
      await r.add(36, 1);
      await r.add(36, 1);
      expect(await r.all(), hasLength(1));
    });

    test('rejects invalid references', () async {
      final r = await _repo();
      expect(() => r.add(0, 1), throwsArgumentError);
      expect(() => r.add(115, 1), throwsArgumentError);
      expect(() => r.add(2, 0), throwsArgumentError);
      expect(await r.all(), isEmpty);
    });

    test('database also rejects an invalid row (CHECK constraint)', () async {
      sqfliteFfiInit();
      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      addTearDown(db.close);
      expect(
        () =>
            db.insert('bookmark', {'surah': 200, 'ayah': 1, 'created_at': 'x'}),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  group('bookmarks screen', () {
    Widget host(List<Bookmark> items) => ProviderScope(
      overrides: [bookmarksProvider.overrideWith((ref) async => items)],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BookmarksScreen(),
      ),
    );

    testWidgets('shows an empty message', (tester) async {
      await tester.pumpWidget(host(const []));
      await tester.pumpAndSettle();
      expect(find.textContaining('No bookmarks yet'), findsOneWidget);
    });

    testWidgets('lists saved ayahs', (tester) async {
      await tester.pumpWidget(
        host(const [Bookmark(id: 1, surah: 2, ayah: 255, createdAt: 'x')]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Al-Baqarah'), findsOneWidget);
      expect(find.text('Ayah 255'), findsOneWidget);
    });
  });
}
