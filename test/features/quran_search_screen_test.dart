import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/features/quran/data/search_providers.dart';
import 'package:noor/features/quran/data/surah_meta_data.dart';
import 'package:noor/features/quran/presentation/search_screen.dart';

void main() {
  testWidgets('the single Quran search finds Surahs as well as Ayahs', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchResultsProvider('Fatiha').overrideWith(
            (ref) async => SearchResults.empty,
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SearchScreen(),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'Fatiha');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(SearchScreen));
    expect(
      find.text(AppLocalizations.of(context).searchSurahs),
      findsOneWidget,
    );
    expect(find.text(surahMetaData.first.transliteration), findsOneWidget);
    expect(find.text(surahMetaData.first.english), findsOneWidget);
  });
}
