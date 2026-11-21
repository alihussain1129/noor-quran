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
  testWidgets('lists surahs with verse counts', (tester) async {
    await tester.pumpWidget(await _host(_two));
    await tester.pumpAndSettle();
    expect(find.text('Al-Fatihah'), findsOneWidget);
    expect(find.text('7 verses'), findsOneWidget);
    expect(find.text('Al-Baqarah'), findsOneWidget);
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
    expect(find.text('Al-Baqarah · Ayah 255'), findsOneWidget);
  });

  testWidgets('ignores an invalid saved position', (tester) async {
    await tester.pumpWidget(
      await _host(_two, prefs: {'lastread.surah': 200, 'lastread.ayah': 3}),
    );
    await tester.pumpAndSettle();
    expect(find.text('Continue reading'), findsNothing);
  });
}
