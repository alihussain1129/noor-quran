import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/bookmark_providers.dart';
import 'package:noor/features/quran/data/quran_models.dart';
import 'package:noor/features/quran/data/quran_providers.dart';
import 'package:noor/features/quran/data/tafseer_blocks_providers.dart';
import 'package:noor/features/quran/data/tafseer_providers.dart';
import 'package:noor/features/quran/data/translation_providers.dart';
import 'package:noor/features/quran/presentation/ayah_badge.dart';
import 'package:noor/features/quran/presentation/surah_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Fixture strings are deliberately fake: tests never contain Quran text.
const _count = 286;
const _ur = TranslationPack(
  id: 'ur.test',
  sourceId: 's1',
  language: 'ur',
  isRtl: true,
  title: 'Test Urdu',
  translator: 'Test Urdu Translator',
);

Future<Widget> _host({int? ayah}) async {
  SharedPreferences.setMockInitialValues({});
  final p = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(p),
      surahAyahsForEditionProvider.overrideWith(
        (ref, key) async => [
          for (var i = 1; i <= _count; i++)
            Ayah(surah: key.surah, number: i, text: 'TEST-AYAH-${key.surah}-$i'),
        ],
      ),
      bismillahProvider.overrideWith((ref) async => 'TEST-BISMILLAH'),
      bookmarksProvider.overrideWith((ref) async => const <Bookmark>[]),
      translationPacksProvider.overrideWith((ref) async => const [_ur]),
      tafseerPacksProvider.overrideWith((ref) async => <TafseerPack>[]),
      tafseerBlocksPacksProvider.overrideWith((ref) async => []),
      translationSurahProvider.overrideWith(
        (ref, key) async => {
          for (var i = 1; i <= _count; i++)
            i: 'TEST-${key.pack}-${key.surah}-$i',
        },
      ),
    ],
    child: MaterialApp.router(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => SurahScreen(number: 2, initialAyah: ayah),
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('a long surah builds only the ayahs near the screen', (t) async {
    await t.pumpWidget(await _host());
    await t.pumpAndSettle();
    expect(find.text('TEST-AYAH-2-1'), findsOneWidget);
    expect(find.byType(AyahBadge).evaluate().length, lessThan(40));
    expect(find.text('TEST-AYAH-2-$_count'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('opening at a far ayah scrolls it into view', (t) async {
    await t.pumpWidget(await _host(ayah: 200));
    await t.pumpAndSettle();
    expect(find.text('TEST-AYAH-2-200'), findsOneWidget);
    expect(find.text('2:200'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('scrolling updates the current ayah', (t) async {
    await t.pumpWidget(await _host());
    await t.pumpAndSettle();
    expect(find.text('2:1'), findsOneWidget);
    await t.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await t.pumpAndSettle();
    expect(find.text('2:1'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
