import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/data/quran_models.dart';
import 'package:noor/features/quran/data/quran_providers.dart';
import 'package:noor/features/quran/presentation/taraweeh_passage_screen.dart';

void main() {
  testWidgets('Taraweeh reader renders only the selected Ayah range',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          surahAyahsProvider.overrideWith(
            (ref, surah) async => [
              Ayah(surah: surah, number: 1, text: 'TEST-AYAH-1'),
              Ayah(surah: surah, number: 2, text: 'TEST-AYAH-2'),
              Ayah(surah: surah, number: 3, text: 'TEST-AYAH-3'),
              Ayah(surah: surah, number: 4, text: 'TEST-AYAH-4'),
            ],
          ),
        ],
        child: const MaterialApp(
          home: TaraweehPassageScreen(
            surah: 2,
            startAyah: 2,
            endAyah: 3,
            episodeId: 'episode-test',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Only Ayahs 2–3'), findsOneWidget);
    expect(find.text('Ayah 2'), findsOneWidget);
    expect(find.text('Ayah 3'), findsOneWidget);
    expect(find.text('TEST-AYAH-2'), findsOneWidget);
    expect(find.text('TEST-AYAH-3'), findsOneWidget);
    expect(find.text('TEST-AYAH-1'), findsNothing);
    expect(find.text('TEST-AYAH-4'), findsNothing);
  });
}
