import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/features/quran/data/tafseer_providers.dart';
import 'package:noor/features/quran/presentation/tafseer_screen.dart';

// Fixture text is fake on purpose.
const _pack = TafseerPack(
  id: 'test-pack',
  sourceId: 'test-source',
  language: 'en',
  isRtl: false,
  title: 'TEST-TITLE',
  author: 'TEST-AUTHOR',
  textFormat: 'plain',
);

Widget _host({required List<TafseerPack> packs}) => ProviderScope(
  overrides: [
    tafseerPacksProvider.overrideWith((ref) async => packs),
    tafseerEntryProvider.overrideWith(
      (ref, key) async => TafseerEntry(
        ayahStart: key.ayah,
        ayahEnd: key.ayah,
        body: 'TEST-BODY-${key.ayah}',
      ),
    ),
  ],
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const TafseerScreen(surah: 1, ayah: 1),
  ),
);

void main() {
  testWidgets('no pack installed shows the honest note', (tester) async {
    await tester.pumpWidget(_host(packs: const []));
    await tester.pumpAndSettle();
    expect(find.textContaining('No tafseer is installed yet'), findsOneWidget);
  });

  testWidgets('shows the selected source and steps to the next ayah', (
    tester,
  ) async {
    await tester.pumpWidget(_host(packs: const [_pack]));
    await tester.pumpAndSettle();
    expect(find.text('TEST-BODY-1'), findsOneWidget);
    expect(find.text('TEST-AUTHOR'), findsWidgets);
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    expect(find.text('TEST-BODY-2'), findsOneWidget);
  });
}
