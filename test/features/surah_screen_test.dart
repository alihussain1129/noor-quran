import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/bookmark_providers.dart';
import 'package:noor/features/quran/data/quran_models.dart';
import 'package:noor/features/quran/data/quran_providers.dart';
import 'package:noor/features/quran/data/surah_meta_data.dart';
import 'package:noor/features/quran/presentation/surah_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Fixture strings are deliberately fake: tests must never contain invented
// Quran text. Real text integrity is covered by the Tanzil tests.
const _bismillah = 'TEST-BISMILLAH';

Future<Widget> _host(
  int surah, {
  int? ayah,
  bool ayahMode = false,
  int count = 3,
}) async {
  SharedPreferences.setMockInitialValues({if (ayahMode) 'reader.mode': 1});
  final p = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(p),
      surahAyahsProvider.overrideWith(
        (ref, s) async => [
          for (var i = 1; i <= count; i++)
            Ayah(surah: s, number: i, text: 'TEST-AYAH-$s-$i'),
        ],
      ),
      bismillahProvider.overrideWith((ref) async => _bismillah),
      bookmarksProvider.overrideWith((ref) async => const <Bookmark>[]),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: SurahScreen(number: surah, initialAyah: ayah),
    ),
  );
}

void main() {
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
    expect(find.text('Tafseer'), findsOneWidget);
  });

  testWidgets('Tafseer and Play say plainly that nothing is installed', (
    tester,
  ) async {
    await tester.pumpWidget(await _host(2, ayahMode: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tafseer'));
    await tester.pump();
    expect(find.textContaining('No tafseer is installed yet'), findsOneWidget);
    await tester.tap(find.text('Play'));
    await tester.pump();
    expect(find.textContaining('Audio is not installed yet'), findsOneWidget);
  });

  testWidgets('an out-of-range surah shows a not-found state', (tester) async {
    await tester.pumpWidget(await _host(200));
    await tester.pumpAndSettle();
    expect(find.text('Surah not found'), findsOneWidget);
  });
}
