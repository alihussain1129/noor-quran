import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/surah_meta_data.dart';
import 'package:noor/features/quran/data/tafseer_providers.dart';
import 'package:noor/features/quran/data/tafseer_search.dart';
import 'package:noor/features/quran/presentation/tafseer_search_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// All text is fake on purpose. None of it is tafseer.
const _p1 = TafseerPack(
  id: 'p1',
  sourceId: 's1',
  language: 'en',
  isRtl: false,
  title: 'TEST ONE',
  author: 'Author A',
  textFormat: 'plain',
);
const _p2 = TafseerPack(
  id: 'p2',
  sourceId: 's2',
  language: 'ur',
  isRtl: true,
  title: 'TEST TWO',
  author: 'Author B',
  textFormat: 'plain',
);

class _FakeRepo implements TafseerSearchRepository {
  List<TafseerSearchHit> hits = const [];
  bool fail = false;
  int calls = 0;
  String? lastQuery;
  String? lastPackId;

  @override
  Future<TafseerSearchPage> search(
    String query, {
    String? packId,
    int limit = tafseerSearchPageSize,
    int offset = 0,
  }) async {
    calls++;
    lastQuery = query;
    lastPackId = packId;
    if (fail) throw StateError('boom');
    return TafseerSearchPage(hits, false, hits.length);
  }
}

const _hit = TafseerSearchHit(
  pack: 'p1',
  surah: 1,
  ayahStart: 1,
  ayahEnd: 3,
  snippet: 'TEST-SNIPPET text',
);

Future<void> _host(
  WidgetTester t,
  _FakeRepo repo, {
  List<TafseerPack> packs = const [_p1],
  String lang = 'en',
  double textScale = 1,
  Map<String, Object> prefs = const {},
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  t.view.physicalSize = const Size(800, 3200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    ProviderScope(
      // Fresh container per _host call so a second call in one test does not
      // reuse provider state from the first.
      key: UniqueKey(),
      overrides: [
        sharedPrefsProvider.overrideWithValue(sp),
        tafseerPacksProvider.overrideWith((ref) async => packs),
        tafseerSearchRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(
        locale: Locale(lang),
        supportedLocales: const [Locale('en'), Locale('ur'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const TafseerSearchScreen(),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _type(WidgetTester t, String text) async {
  await t.enterText(find.byType(TextField), text);
  await t.pump(const Duration(milliseconds: 350));
  await t.pump();
}

String _en(String k) => tafseerSearchStrings['en']![k]!;

void main() {
  testWidgets('with no pack installed it says so and offers no search box', (
    t,
  ) async {
    await _host(t, _FakeRepo(), packs: const []);
    expect(find.text(_en('noPacks')), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('before typing it asks for at least 2 characters', (t) async {
    final repo = _FakeRepo();
    await _host(t, repo);
    expect(find.text(_en('prompt')), findsOneWidget);
    await _type(t, 'a');
    expect(repo.calls, 0);
  });

  testWidgets('a search shows each hit with its reference and snippet', (
    t,
  ) async {
    final repo = _FakeRepo()..hits = const [_hit];
    await _host(t, repo);
    await _type(t, 'ab');
    expect(repo.lastQuery, 'ab');
    expect(
      find.text('${surahMetaData[0].transliteration} 1:1-3'),
      findsOneWidget,
    );
    expect(find.text('TEST-SNIPPET text'), findsOneWidget);
  });

  testWidgets('no match shows the no-results note', (t) async {
    await _host(t, _FakeRepo());
    await _type(t, 'zz');
    expect(find.text(_en('noResults')), findsOneWidget);
  });

  testWidgets('a failing search shows an error with retry', (t) async {
    final repo = _FakeRepo()..fail = true;
    await _host(t, repo);
    await _type(t, 'ab');
    expect(find.text(_en('error')), findsOneWidget);
    repo.fail = false;
    await t.tap(find.text(_en('retry')));
    await t.pump();
    await t.pump();
    expect(find.text(_en('error')), findsNothing);
  });

  testWidgets('choosing a source limits the search to that pack', (t) async {
    final repo = _FakeRepo()..hits = const [_hit];
    await _host(t, repo, packs: const [_p1, _p2]);
    await _type(t, 'ab');
    expect(repo.lastPackId, isNull);
    await t.tap(find.widgetWithText(ChoiceChip, 'Author B'));
    await t.pump();
    await t.pump();
    expect(repo.lastPackId, 'p2');
  });

  testWidgets('continue reading shows only for a pack that is installed', (
    t,
  ) async {
    const saved = {
      'tafseer.lastread.pack': 'p1',
      'tafseer.lastread.surah': 2,
      'tafseer.lastread.ayah': 5,
    };
    await _host(t, _FakeRepo(), prefs: saved);
    expect(find.textContaining(_en('continueReading')), findsOneWidget);
    await _host(t, _FakeRepo(), packs: const [_p2], prefs: saved);
    expect(find.textContaining(_en('continueReading')), findsNothing);
  });

  testWidgets('Urdu and Arabic show their labels and read right to left', (
    t,
  ) async {
    for (final lang in ['ur', 'ar']) {
      await _host(t, _FakeRepo(), lang: lang);
      expect(
        find.text(tafseerSearchStrings[lang]!['title']!),
        findsOneWidget,
        reason: lang,
      );
      expect(
        Directionality.of(t.element(find.byType(TafseerSearchScreen))),
        TextDirection.rtl,
        reason: lang,
      );
    }
  });

  testWidgets('large text does not overflow', (t) async {
    final repo = _FakeRepo()..hits = const [_hit, _hit];
    await _host(t, repo, packs: const [_p1, _p2], textScale: 2);
    await _type(t, 'ab');
    expect(t.takeException(), isNull);
  });

  test('English, Urdu and Arabic labels have exactly the same keys', () {
    final en = tafseerSearchStrings['en']!.keys.toSet();
    expect(tafseerSearchStrings['ur']!.keys.toSet(), en);
    expect(tafseerSearchStrings['ar']!.keys.toSet(), en);
    for (final lang in tafseerSearchStrings.values) {
      for (final v in lang.values) {
        expect(v.trim(), isNotEmpty);
      }
    }
  });
}
