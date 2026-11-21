import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/features/quran/data/quran_models.dart';
import 'package:noor/features/quran/data/quran_providers.dart';
import 'package:noor/features/quran/presentation/quran_screen.dart';

Widget _host(List<SurahInfo> surahs) => ProviderScope(
  overrides: [surahListProvider.overrideWith((ref) async => surahs)],
  child: const MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: QuranScreen(),
  ),
);

void main() {
  testWidgets('lists surahs with verse counts', (tester) async {
    await tester.pumpWidget(
      _host(const [
        SurahInfo(number: 1, ayahCount: 7),
        SurahInfo(number: 2, ayahCount: 286),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Al-Fatihah'), findsOneWidget);
    expect(find.text('7 verses'), findsOneWidget);
    expect(find.text('Al-Baqarah'), findsOneWidget);
  });

  testWidgets('shows the not-installed message when there is no text', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const []));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'The Quran text is not installed yet. It is added only after its source licence is verified.',
      ),
      findsOneWidget,
    );
  });
}
