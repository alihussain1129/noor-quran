import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/tafseer_position.dart';
import 'package:noor/features/quran/data/tafseer_providers.dart';
import 'package:noor/features/quran/data/tafseer_blocks_providers.dart';
import 'package:noor/features/quran/presentation/tafseer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Fixture text is fake on purpose.
const _blockPack = TafseerBlocksPackInfo(
  id: 'block-pack',
  sourceId: 'block-source',
  title: 'BLOCK-TITLE',
  author: 'BLOCK-AUTHOR',
  language: 'ur',
  attribution: 'BLOCK-ATTRIBUTION',
  blockCount: 1,
);

const _pack = TafseerPack(
  id: 'test-pack',
  sourceId: 'test-source',
  language: 'en',
  isRtl: false,
  title: 'TEST-TITLE',
  author: 'TEST-AUTHOR',
  textFormat: 'plain',
);

Future<SharedPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

Widget _host({
  required List<TafseerPack> packs,
  required SharedPreferences prefs,
  List<TafseerBlocksPackInfo> blockPacks = const [],
}) => ProviderScope(
  overrides: [
    sharedPrefsProvider.overrideWithValue(prefs),
    tafseerPacksProvider.overrideWith((ref) async => packs),
    tafseerBlocksPacksProvider.overrideWith((ref) async => blockPacks),
    tafseerBlocksForAyahProvider.overrideWith(
      (ref, key) async => [
        const TafseerBlock(
          id: 1,
          surah: 1,
          ayahStart: 1,
          ayahEnd: 1,
          type: 'ayah',
          text: 'BLOCK-BODY',
        ),
      ],
    ),
    tafseerBlocksForSurahProvider.overrideWith((ref, key) async => const []),
    tafseerEntryProvider.overrideWith(
      (ref, key) async => TafseerEntry(
        ayahStart: key.ayah,
        ayahEnd: key.ayah,
        body: 'TEST-BODY-${key.ayah}',
      ),
    ),
  ],
  child: const MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: TafseerScreen(surah: 1, ayah: 1),
  ),
);

void main() {
  testWidgets('prefers the bundled block edition when both stores have packs', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        packs: const [_pack],
        blockPacks: const [_blockPack],
        prefs: await _prefs(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('BLOCK-BODY'), findsOneWidget);
    expect(find.text('BLOCK-AUTHOR'), findsOneWidget);
    expect(find.text('TEST-BODY-1'), findsNothing);
  });

  testWidgets('no pack installed shows the honest note', (tester) async {
    await tester.pumpWidget(_host(packs: const [], prefs: await _prefs()));
    await tester.pumpAndSettle();
    expect(find.textContaining('No tafseer is installed yet'), findsOneWidget);
  });

  testWidgets('shows the selected source and steps to the next ayah', (
    tester,
  ) async {
    await tester.pumpWidget(_host(packs: const [_pack], prefs: await _prefs()));
    await tester.pumpAndSettle();
    expect(find.text('TEST-BODY-1'), findsOneWidget);
    expect(find.text('TEST-AUTHOR'), findsWidgets);
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    expect(find.text('TEST-BODY-2'), findsOneWidget);
  });

  testWidgets('opening and stepping saves the reading position', (
    tester,
  ) async {
    final prefs = await _prefs();
    await tester.pumpWidget(_host(packs: const [_pack], prefs: prefs));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(
      tester.element(find.byType(TafseerScreen)),
    );
    expect(
      c.read(tafseerLastReadProvider),
      const TafseerPosition('test-pack', 1, 1),
    );
    expect(prefs.getString('tafseer.lastread.pack'), 'test-pack');
    expect(prefs.getInt('tafseer.lastread.ayah'), 1);
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    expect(
      c.read(tafseerLastReadProvider),
      const TafseerPosition('test-pack', 1, 2),
    );
    expect(prefs.getInt('tafseer.lastread.ayah'), 2);
  });

  testWidgets('with no pack installed nothing is saved', (tester) async {
    final prefs = await _prefs();
    await tester.pumpWidget(_host(packs: const [], prefs: prefs));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(
      tester.element(find.byType(TafseerScreen)),
    );
    expect(c.read(tafseerLastReadProvider), isNull);
    expect(prefs.getString('tafseer.lastread.pack'), isNull);
  });
}
