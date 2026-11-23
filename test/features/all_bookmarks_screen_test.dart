import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/features/hadith/data/hadith_providers.dart';
import 'package:noor/features/more/presentation/all_bookmarks_screen.dart';
import 'package:noor/features/quran/data/bookmark_providers.dart';
import 'package:noor/features/quran/data/bookmark_repository.dart';
import 'package:noor/features/quran/data/surah_names.dart';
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

Future<void> _host(WidgetTester t, BookmarkRepository repo) async {
  t.view.physicalSize = const Size(800, 3200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const AllBookmarksScreen()),
      GoRoute(
        path: '/quran/surah/:n',
        builder: (_, s) => Scaffold(
          body: Text(
            'SURAH-${s.pathParameters['n']}-${s.uri.queryParameters['ayah']}',
          ),
        ),
      ),
    ],
  );
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        bookmarkRepositoryProvider.overrideWithValue(repo),
        hadithStoreProvider.overrideWith((ref) async => null),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
      ),
    ),
  );
  await _settle(t);
}

/// Real database work finishes only outside the fake clock, so let it run
/// for real, then pump the result into the widget tree.
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await t.pump();
  }
}

void main() {
  testWidgets('with no bookmarks it shows the empty note and no Hadith '
      'section', (t) async {
    final repo = (await t.runAsync(_repo))!;
    await _host(t, repo);
    expect(find.textContaining('No bookmarks yet'), findsOneWidget);
    expect(find.text('Quran'), findsOneWidget);
    expect(find.text('Hadith'), findsNothing);
  });

  testWidgets('a Quran bookmark is listed and opens that ayah', (t) async {
    final repo = (await t.runAsync(_repo))!;
    await t.runAsync(() => repo.add(2, 255));
    await _host(t, repo);
    expect(find.text(surahNames[1]), findsOneWidget);
    expect(find.text('Ayah 255'), findsOneWidget);
    await t.tap(find.text(surahNames[1]));
    await t.pumpAndSettle();
    expect(find.text('SURAH-2-255'), findsOneWidget);
  });

  testWidgets('removing a Quran bookmark takes it off the list', (t) async {
    final repo = (await t.runAsync(_repo))!;
    await t.runAsync(() => repo.add(36, 1));
    await _host(t, repo);
    expect(find.text('Ayah 1'), findsOneWidget);
    await t.tap(find.byIcon(Icons.delete_outline_rounded));
    await t.pump();
    await _settle(t);
    expect(find.text('Ayah 1'), findsNothing);
  });
}
