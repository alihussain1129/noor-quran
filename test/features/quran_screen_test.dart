import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/quran_models.dart';
import 'package:noor/features/quran/data/quran_providers.dart';
import 'package:noor/features/quran/presentation/quran_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Widget> _host(
  List<SurahInfo> surahs, {
  Map<String, Object> prefs = const {},
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      surahListProvider.overrideWith((ref) async => surahs),
      sharedPrefsProvider.overrideWithValue(p),
    ],
    child: const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: QuranScreen(),
    ),
  );
}

const _two = [
  SurahInfo(number: 1, ayahCount: 7),
  SurahInfo(number: 2, ayahCount: 286),
];

void main() {
  testWidgets('lists surahs with names and verse counts', (tester) async {
    await tester.pumpWidget(await _host(_two));
    await tester.pumpAndSettle();
    expect(find.text('Al-Faatiha · The Opening'), findsOneWidget);
    expect(find.text('7 verses'), findsOneWidget);
    expect(find.text('Al-Baqara · The Cow'), findsOneWidget);
    expect(find.text('Continue reading'), findsNothing);
  });

  testWidgets('shows the not-installed message when there is no text', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(const []));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'The Quran text is not installed yet. It is added only after its source licence is verified.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows a continue-reading card for a saved position', (
    tester,
  ) async {
    await tester.pumpWidget(
      await _host(_two, prefs: {'lastread.surah': 2, 'lastread.ayah': 255}),
    );
    await tester.pumpAndSettle();
    expect(find.text('Continue reading'), findsOneWidget);
    expect(find.text('Ayah 255 of 286'), findsOneWidget);
  });

  testWidgets('ignores an invalid saved position', (tester) async {
    await tester.pumpWidget(
      await _host(_two, prefs: {'lastread.surah': 200, 'lastread.ayah': 3}),
    );
    await tester.pumpAndSettle();
    expect(find.text('Continue reading'), findsNothing);
  });

  testWidgets('Surah discovery supports inline search', (tester) async {
    await tester.pumpWidget(await _host(_two));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.manage_search_rounded), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Al-Baqara · The Cow'), findsOneWidget);
    expect(find.text('Al-Faatiha · The Opening'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Baqara');
    await tester.pumpAndSettle();
    expect(find.text('Al-Baqara · The Cow'), findsOneWidget);
    expect(find.text('Al-Faatiha · The Opening'), findsNothing);
  });

  testWidgets('Quran home exposes primary and secondary destinations', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(_two));
    await tester.pumpAndSettle();
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Listen'), findsOneWidget);
    expect(find.text('My Library'), findsOneWidget);

    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Tafseer'), findsOneWidget);
    expect(find.text('Downloads'), findsOneWidget);
    expect(find.text('Search Tafseer'), findsOneWidget);
  });

  testWidgets('Madani filter hides Makki surahs', (tester) async {
    await tester.pumpWidget(await _host(_two));
    await tester.pumpAndSettle();
    // The first "Madani" text is the filter chip (it precedes the list).
    await tester.tap(find.text('Madani').first);
    await tester.pumpAndSettle();
    expect(find.text('Al-Baqara · The Cow'), findsOneWidget);
    expect(find.text('Al-Faatiha · The Opening'), findsNothing);
  });

  testWidgets('favourites filter shows an empty state before any star', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(_two));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.star_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('No favourite surahs yet'), findsOneWidget);
  });
}
