import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/app/theme/noor_reader_palette.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/tafseer_blocks_providers.dart';
import 'package:noor/features/quran/data/tafseer_inline.dart';
import 'package:noor/features/quran/presentation/ayah_tafseer.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _pack = TafseerBlocksPackInfo(
  id: 'saadi',
  sourceId: 'quranenc_urdu_saadi_ur',
  title: "Tafsir al-Sa'di (Urdu)",
  author: 'Abd al-Rahman ibn Nasir al-Sa\'di',
  language: 'ur',
  attribution: 'QuranEnc.com',
  blockCount: 1,
);

const _block = TafseerBlock(
  id: 1,
  surah: 1,
  ayahStart: 1,
  ayahEnd: 1,
  type: 'ayah',
  text: 'یہ آزمائشی تفسیری عبارت ہے۔',
);

Future<SharedPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues({
    'quran.tafseerInline.on': true,
    'quran.tafseerInline.pack': 'saadi',
  });
  return SharedPreferences.getInstance();
}

Widget _host({
  required SharedPreferences prefs,
  bool failPacks = false,
}) => ProviderScope(
  overrides: [
    sharedPrefsProvider.overrideWithValue(prefs),
    tafseerBlocksPacksProvider.overrideWith(
      (ref) async {
        if (failPacks) throw StateError('fixture failure');
        return const [_pack];
      },
    ),
    tafseerSurahBlocksProvider.overrideWith(
      (ref, key) async => const {1: [_block]},
    ),
  ],
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: AyahTafseer(
        surah: 1,
        ayah: 1,
        palette: NoorReaderPalette.light,
      ),
    ),
  ),
);

void main() {
  testWidgets('inline Tafseer renders the selected edition under its Ayah', (
    tester,
  ) async {
    await tester.pumpWidget(_host(prefs: await _prefs()));
    await tester.pumpAndSettle();

    expect(find.text("Tafsir al-Sa'di (Urdu)"), findsOneWidget);
    expect(find.text('یہ آزمائشی تفسیری عبارت ہے۔'), findsOneWidget);
  });

  testWidgets('inline Tafseer exposes retry when the pack store fails', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(prefs: await _prefs(), failPacks: true),
    );
    await tester.pumpAndSettle();

    expect(find.text('This tafseer could not be read.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}
