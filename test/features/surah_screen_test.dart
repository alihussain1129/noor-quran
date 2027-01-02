import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/bookmark_providers.dart';
import 'package:noor/features/quran/data/quran_models.dart';
import 'package:noor/features/quran/data/quran_providers.dart';
import 'package:noor/features/quran/data/quran_structure.dart';
import 'package:noor/features/quran/data/surah_meta_data.dart';
import 'package:noor/features/quran/data/tafseer_blocks_providers.dart';
import 'package:noor/features/quran/data/tafseer_providers.dart';
import 'package:noor/features/quran/data/translation_providers.dart';
import 'package:noor/features/quran/presentation/ayah_badge.dart';
import 'package:noor/features/quran/presentation/ayah_translations.dart';
import 'package:noor/features/quran/presentation/surah_screen.dart';
import 'package:noor/features/quran/presentation/tafseer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Fixture strings are deliberately fake: tests must never contain invented
// Quran text. Real text integrity is covered by the Tanzil tests.
const _bismillah = 'TEST-BISMILLAH';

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
  int? ayah,
  int? passageStart,
  int? passageEnd,
  String? episodeId,
  bool ayahMode = false,
  int count = 3,
  List<TranslationPack> packs = const [],
  List<TafseerPack> tafseer = const [],
  bool english = false,
}) async {
  SharedPreferences.setMockInitialValues({
    if (ayahMode) 'reader.mode': 1,
    if (english) 'reader.show_english': true,
  });
  final p = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(p),
      surahAyahsForEditionProvider.overrideWith(
        (ref, key) async => [
          for (var i = 1; i <= count; i++)
            Ayah(
              surah: key.surah,
              number: i,
              text: i == 1 && surah != 1 && surah != 9
                  ? '$_bismillah TEST-AYAH-$surah-$i'
                  : 'TEST-AYAH-$surah-$i',
            ),
        ],
      ),
      bismillahProvider.overrideWith((ref) async => _bismillah),
      bookmarksProvider.overrideWith((ref) async => const <Bookmark>[]),
      translationPacksProvider.overrideWith((ref) async => packs),
      tafseerPacksProvider.overrideWith((ref) async => tafseer),
      tafseerBlocksPacksProvider.overrideWith((ref) async => []),
      tafseerEntryProvider.overrideWith(
        (ref, key) async => TafseerEntry(
          ayahStart: key.ayah,
          ayahEnd: key.ayah,
          body: 'TEST-TAFSEER-${key.pack}-${key.surah}-${key.ayah}',
        ),
      ),
      translationSurahProvider.overrideWith(
        (ref, key) async => {
          for (var i = 1; i <= count; i++)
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
            builder: (_, _) => SurahScreen(
              number: surah,
              initialAyah: ayah,
              passageStartAyah: passageStart,
              passageEndAyah: passageEnd,
              episodeId: episodeId,
            ),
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

class _TestPathProviderPlatform extends PathProviderPlatform {
  _TestPathProviderPlatform(this.supportPath);

  final String supportPath;

  @override
  Future<String?> getApplicationSupportPath() async => supportPath;
}

void main() {
  testWidgets('Taraweeh passage uses the standard reader and bounds its Ayahs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      await _host(
        2,
        ayah: 2,
        passageStart: 2,
        passageEnd: 3,
        episodeId: 'episode-test',
        count: 4,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(surahMetaData[1].transliteration), findsOneWidget);
    expect(find.text('TEST-AYAH-2-2'), findsOneWidget);
    expect(find.text('TEST-AYAH-2-3'), findsOneWidget);
    expect(find.text('TEST-AYAH-2-1'), findsNothing);
    expect(find.text('TEST-AYAH-2-4'), findsNothing);
    expect(find.byType(AyahBadge), findsNWidgets(2));
  });

  testWidgets('bounded ayah mode starts at the absolute passage Ayah', (
    tester,
  ) async {
    await tester.pumpWidget(
      await _host(
        2,
        ayah: 2,
        passageStart: 2,
        passageEnd: 3,
        episodeId: 'episode-test',
        ayahMode: true,
        count: 4,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2:2'), findsOneWidget);
    expect(find.text('TEST-AYAH-2-2'), findsOneWidget);
    expect(find.text('TEST-AYAH-2-1'), findsNothing);
    expect(find.text('TEST-AYAH-2-4'), findsNothing);
  });

  testWidgets('header shows the Tanzil name, meaning and reference', (
    tester,
  ) async {
    final meta = surahMetaData[1];
    await tester.pumpWidget(await _host(2));
    await tester.pumpAndSettle();
    expect(find.text(meta.transliteration), findsOneWidget);
    expect(find.text('2:1'), findsOneWidget);
    expect(find.textContaining(meta.english), findsOneWidget);
    expect(find.text('TEST-AYAH-2-1'), findsOneWidget);
  });

  testWidgets('a normal surah shows the bismillah above its ayahs', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(2));
    await tester.pumpAndSettle();
    expect(find.text(_bismillah), findsOneWidget);
    expect(find.text('TEST-AYAH-2-1'), findsOneWidget);
    expect(find.text('$_bismillah TEST-AYAH-2-1'), findsNothing);
  });

  testWidgets('Al-Fatihah does not duplicate the bismillah', (tester) async {
    await tester.pumpWidget(await _host(1));
    await tester.pumpAndSettle();
    expect(find.text(_bismillah), findsNothing);
  });

  testWidgets('At-Tawbah has no opening bismillah', (tester) async {
    await tester.pumpWidget(await _host(9));
    await tester.pumpAndSettle();
    expect(find.text(_bismillah), findsNothing);
    expect(find.text(surahMetaData[8].transliteration), findsOneWidget);
  });

  testWidgets('ayah mode shows an honest empty translation state', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(2, ayah: 2, ayahMode: true));
    await tester.pumpAndSettle();
    expect(find.text('TEST-AYAH-2-2'), findsOneWidget);
    expect(
      find.textContaining('No translation is installed yet'),
      findsOneWidget,
    );
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('Bookmark'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
    expect(tafseerAction(), findsOneWidget);
  });

  testWidgets('ayah mode shows each translation with its translator', (
    tester,
  ) async {
    await tester.pumpWidget(
      await _host(
        2,
        ayah: 2,
        ayahMode: true,
        packs: const [_en, _ur],
        english: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('TEST-ur.test-2-2'), findsOneWidget);
    expect(find.text('TEST-en.test-2-2'), findsOneWidget);
    expect(find.text('Test Urdu Translator'), findsOneWidget);
    expect(find.text('Test English Translator'), findsOneWidget);
    expect(
      find.textContaining('No translation is installed yet'),
      findsNothing,
    );
  });

  testWidgets('Urdu is Nastaliq and right-to-left, English is left-to-right', (
    tester,
  ) async {
    await tester.pumpWidget(
      await _host(
        2,
        ayah: 2,
        ayahMode: true,
        packs: const [_en, _ur],
        english: true,
      ),
    );
    await tester.pumpAndSettle();
    final ur = tester.widget<Text>(find.text('TEST-ur.test-2-2'));
    expect(ur.style?.fontFamily, urduFontFamily);
    expect(ur.textDirection, TextDirection.rtl);
    final en = tester.widget<Text>(find.text('TEST-en.test-2-2'));
    expect(en.style?.fontFamily, 'Manrope');
    expect(en.textDirection, TextDirection.ltr);
  });

  testWidgets(
    'continuous mode puts translations and a badge under every ayah',
    (tester) async {
      // The list is lazy, so the window must be tall enough for all 3 ayahs.
      tester.view.physicalSize = const Size(800, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        await _host(2, packs: const [_en, _ur], english: true),
      );
      await tester.pumpAndSettle();
      for (var i = 1; i <= 3; i++) {
        expect(find.text('TEST-AYAH-2-$i'), findsOneWidget);
        expect(find.text('TEST-ur.test-2-$i'), findsOneWidget);
        expect(find.text('TEST-en.test-2-$i'), findsOneWidget);
      }
      expect(find.byType(AyahBadge), findsNWidgets(3));
      expect(find.text('Test Urdu Translator'), findsNWidgets(3));
    },
  );

  testWidgets('Tafseer fallback and Quran audio catalogue opens', (
    tester,
  ) async {
    final audioTestDir = await tester.runAsync(
      () => Directory.systemTemp.createTemp('noor-audio-test-'),
    );
    if (audioTestDir == null) {
      throw StateError('Could not create the audio test directory.');
    }

    final previousPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TestPathProviderPlatform(
      audioTestDir.path,
    );

    addTearDown(() async {
      PathProviderPlatform.instance = previousPathProvider;
      await tester.runAsync(() async {
        if (await audioTestDir.exists()) {
          await audioTestDir.delete(recursive: true);
        }
      });
    });

    await tester.pumpWidget(await _host(2, ayahMode: true));
    await tester.pumpAndSettle();
    await tester.tap(tafseerAction());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('No tafseer is installed yet'), findsOneWidget);

    // Let the snackbar finish before opening the audio catalogue.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pump();

    // Allow real filesystem I/O to finish without waiting for the
    // indeterminate loading indicator to become idle.
    for (
      var attempt = 0;
      attempt < 30 && find.text('Al-Faatiha').evaluate().isEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.text('Quran audio'), findsOneWidget);
    expect(
      find.text('Mishary Rashid Alafasy · Hafs an Asim · Murattal'),
      findsOneWidget,
    );
    expect(find.text('Al-Faatiha'), findsOneWidget);
    expect(find.text('The Opening · 7 Ayahs'), findsOneWidget);
    expect(find.byTooltip('Download for offline playback'), findsWidgets);
    await tester.tap(find.byType(DropdownButtonFormField<bool>));
    await tester.pumpAndSettle();
    expect(find.text('Sheikh Muhammad Al-Luhaidan'), findsOneWidget);
  });

  testWidgets('the strip shows the juz, page and ayah of the current ayah', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(2, ayah: 2, ayahMode: true));
    await tester.pumpAndSettle();
    Finder cell(String key, String text) => find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.text(text),
    );
    expect(cell('strip-juz', '${juzOf(2, 2)}'), findsOneWidget);
    expect(cell('strip-page', '${pageOf(2, 2)}'), findsOneWidget);
    expect(cell('strip-ayah', '2'), findsOneWidget);
  });

  testWidgets('the strip follows the ayah when you move to the next one', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(2, ayah: 1, ayahMode: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next ayah'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('strip-ayah')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('opening a surah at its last ayah gives a valid strip', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(1, ayah: 9999, ayahMode: true));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('strip-ayah')),
        matching: find.text('${surahMetaData[0].ayahs}'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('strip-juz')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'Tafseer opens its own screen with the pack author when one is installed',
    (tester) async {
      const pack = TafseerPack(
        id: 't1',
        sourceId: 's3',
        language: 'ur',
        isRtl: true,
        title: 'Test tafseer',
        author: 'Test Tafseer Author',
        textFormat: 'plain',
      );
      await tester.pumpWidget(
        await _host(2, ayah: 2, ayahMode: true, tafseer: const [pack]),
      );
      await tester.pumpAndSettle();
      await tester.tap(tafseerAction());
      await tester.pumpAndSettle();
      expect(find.text('Test Tafseer Author'), findsWidgets);
      expect(find.text('TEST-TAFSEER-t1-2-2'), findsOneWidget);
      expect(find.textContaining('No tafseer is installed yet'), findsNothing);
    },
  );

  testWidgets('reading mode is grouped in reader settings', (tester) async {
    await tester.pumpWidget(await _host(2, ayah: 2, ayahMode: true));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Reading settings'));
    await tester.pumpAndSettle();

    expect(find.text('Reading mode'), findsOneWidget);
    expect(find.text('Continuous'), findsOneWidget);
    expect(find.text('Ayah by Ayah'), findsOneWidget);

    await tester.tap(find.text('Continuous'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('reader.mode'), 0);
  });

  testWidgets('a translation can be hidden from the reading settings', (
    tester,
  ) async {
    await tester.pumpWidget(
      await _host(
        2,
        ayah: 2,
        ayahMode: true,
        packs: const [_en, _ur],
        english: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('TEST-ur.test-2-2'), findsOneWidget);

    await tester.tap(find.byTooltip('Reading settings'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(SwitchListTile, 'Test Urdu Translator'),
    );
    await tester.pumpAndSettle();

    expect(find.text('TEST-ur.test-2-2'), findsNothing);
    expect(find.text('TEST-en.test-2-2'), findsOneWidget);
  });

  testWidgets('hiding every translation shows no empty-state card', (
    tester,
  ) async {
    await tester.pumpWidget(
      await _host(
        2,
        ayah: 2,
        ayahMode: true,
        packs: const [_en],
        english: true,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Reading settings'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(SwitchListTile, 'Test English Translator'),
    );
    await tester.pumpAndSettle();
    expect(find.text('TEST-en.test-2-2'), findsNothing);
    expect(
      find.textContaining('No translation is installed yet'),
      findsNothing,
    );
  });

  testWidgets('an out-of-range surah shows a not-found state', (tester) async {
    await tester.pumpWidget(await _host(200));
    await tester.pumpAndSettle();
    expect(find.text('Surah not found'), findsOneWidget);
  });
}

/// The per-ayah Tafseer action. The reader's Tafseer ON/OFF pill has the same
/// label (single line), so tests must not match by text alone.
Finder tafseerAction() => find.byWidgetPredicate(
  (w) => w is Text && w.data == 'Tafseer' && w.maxLines != 1,
  description: 'Tafseer action text',
);
