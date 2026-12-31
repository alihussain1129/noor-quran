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
import 'package:noor/features/quran/presentation/surah_screen.dart';
import 'package:noor/features/quran/presentation/tafseer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Fixture strings are deliberately fake: tests must never contain invented
// Quran text or translations.
const _ur = TranslationPack(
  id: 'ur.test',
  sourceId: 's1',
  language: 'ur',
  isRtl: true,
  title: 'Test Urdu',
  translator: 'Test Urdu Translator',
);
const _en = TranslationPack(
  id: 'en.test',
  sourceId: 's2',
  language: 'en',
  isRtl: false,
  title: 'Test English',
  translator: 'Test English Translator',
);

Future<Widget> _host(
  int surah, {
  int ayah = 2,
  bool english = false,
  Set<String> missing = const {},
}) async {
  SharedPreferences.setMockInitialValues({
    'reader.mode': 1,
    if (english) 'reader.show_english': true,
  });
  final p = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(p),
      surahAyahsForEditionProvider.overrideWith(
        (ref, key) async => [
          for (var i = 1; i <= 3; i++)
            Ayah(surah: key.surah, number: i, text: 'TEST-AYAH-${key.surah}-$i'),
        ],
      ),
      bismillahProvider.overrideWith((ref) async => 'TEST-BISMILLAH'),
      bookmarksProvider.overrideWith((ref) async => const <Bookmark>[]),
      translationPacksProvider.overrideWith((ref) async => const [_en, _ur]),
      tafseerPacksProvider.overrideWith((ref) async => <TafseerPack>[]),
      tafseerBlocksPacksProvider.overrideWith((ref) async => []),
      translationSurahProvider.overrideWith(
        (ref, key) async => missing.contains(key.pack)
            ? <int, String>{}
            : {
                for (var i = 1; i <= 3; i++)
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
            builder: (_, _) => SurahScreen(number: surah, initialAyah: ayah),
          ),
          GoRoute(
            path: '/quran/tafseer/:s/:a',
            builder: (_, state) => TafseerScreen(
              surah: int.parse(state.pathParameters['s']!),
              ayah: int.parse(state.pathParameters['a']!),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Reading settings'));
  await tester.pumpAndSettle();
}

Finder get _englishSwitch =>
    find.widgetWithText(SwitchListTile, 'English translation');

void main() {
  testWidgets('Arabic and Urdu show, English is hidden by default', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(2));
    await tester.pumpAndSettle();
    expect(find.text('TEST-AYAH-2-2'), findsOneWidget);
    expect(find.text('TEST-ur.test-2-2'), findsOneWidget);
    expect(find.text('TEST-en.test-2-2'), findsNothing);
  });

  testWidgets('turning English on shows it and keeps Arabic and Urdu', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(2));
    await tester.pumpAndSettle();
    await _openSettings(tester);
    await tester.tap(_englishSwitch);
    await tester.pumpAndSettle();
    expect(find.text('TEST-en.test-2-2'), findsOneWidget);
    expect(find.text('TEST-ur.test-2-2'), findsOneWidget);
    expect(find.text('TEST-AYAH-2-2'), findsOneWidget);
  });

  testWidgets('turning English off hides only English', (tester) async {
    await tester.pumpWidget(await _host(2, english: true));
    await tester.pumpAndSettle();
    expect(find.text('TEST-en.test-2-2'), findsOneWidget);
    await _openSettings(tester);
    await tester.tap(_englishSwitch);
    await tester.pumpAndSettle();
    expect(find.text('TEST-en.test-2-2'), findsNothing);
    expect(find.text('TEST-ur.test-2-2'), findsOneWidget);
    expect(find.text('TEST-AYAH-2-2'), findsOneWidget);
  });

  testWidgets('the choice is stored and read back after a restart', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(2));
    await tester.pumpAndSettle();
    await _openSettings(tester);
    await tester.tap(_englishSwitch);
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('reader.show_english'), isTrue);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(await _host(2, english: true));
    await tester.pumpAndSettle();
    expect(find.text('TEST-en.test-2-2'), findsOneWidget);
  });

  testWidgets('Urdu sits above English', (tester) async {
    await tester.pumpWidget(await _host(2, english: true));
    await tester.pumpAndSettle();
    final urduTop = tester.getTopLeft(find.text('TEST-ur.test-2-2')).dy;
    final englishTop = tester.getTopLeft(find.text('TEST-en.test-2-2')).dy;
    expect(urduTop, lessThan(englishTop));
  });

  testWidgets('a missing English ayah shows nothing and does not crash', (
    tester,
  ) async {
    await tester.pumpWidget(
      await _host(2, english: true, missing: {'en.test'}),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('TEST-AYAH-2-2'), findsOneWidget);
    expect(find.text('TEST-ur.test-2-2'), findsOneWidget);
    expect(find.text('TEST-en.test-2-2'), findsNothing);
  });

  testWidgets('Urdu and English map to the right surah and ayah', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(3, ayah: 3, english: true));
    await tester.pumpAndSettle();
    expect(find.text('TEST-AYAH-3-3'), findsOneWidget);
    expect(find.text('TEST-ur.test-3-3'), findsOneWidget);
    expect(find.text('TEST-en.test-3-3'), findsOneWidget);
  });

  testWidgets('the Tarjuma pill hides and shows the translations', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(2));
    await tester.pumpAndSettle();
    expect(find.text('TEST-ur.test-2-2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tarjuma-switch')));
    await tester.pumpAndSettle();
    expect(find.text('TEST-ur.test-2-2'), findsNothing);
    expect(find.text('TEST-AYAH-2-2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tarjuma-switch')));
    await tester.pumpAndSettle();
    expect(find.text('TEST-ur.test-2-2'), findsOneWidget);
  });

  testWidgets('the Tafseer action does not depend on the English switch', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(2));
    await tester.pumpAndSettle();
    expect(tafseerAction(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(await _host(2, english: true));
    await tester.pumpAndSettle();
    expect(tafseerAction(), findsOneWidget);
  });
}

/// The per-ayah Tafseer action. The reader's Tafseer ON/OFF pill has the same
/// label (single line), so tests must not match by text alone.
Finder tafseerAction() => find.byWidgetPredicate(
  (w) => w is Text && w.data == 'Tafseer' && w.maxLines != 1,
  description: 'Tafseer action text',
);
