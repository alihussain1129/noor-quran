import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/content_models.dart';
import 'package:noor/core/content/content_providers.dart';
import 'package:noor/features/duas/data/duas_providers.dart';
import 'package:noor/features/duas/presentation/dua_detail_screen.dart';
import 'package:noor/features/duas/presentation/duas_screen.dart';

// SYNTHETIC TEST DATA. None of this text is a real dua.
const _pack = DuaPack(
  id: 'p1',
  sourceId: 's1',
  title: 'SYNTHETIC PACK',
  sourceName: 'Synthetic Source',
  edition: 'Synthetic Edition',
  attribution: 'SYNTHETIC ATTRIBUTION',
);

const _e1 = DuaEntry(
  packId: 'p1',
  entryId: 'one',
  category: 'SYN CAT A',
  arabic: 'SYNTHETIC ARABIC ONE',
  transliteration: 'synthetic translit',
  translations: {'ur': 'SYNTHETIC URDU', 'en': 'SYNTHETIC ENGLISH'},
  reference: 'SYNTHETIC REF',
);

const _e2 = DuaEntry(
  packId: 'p1',
  entryId: 'two',
  category: 'SYN CAT A',
  arabic: 'SYNTHETIC ARABIC TWO',
  title: 'SYNTHETIC TITLE TWO',
);

RegistryEntry _registry(VerificationStatus s, {bool allowed = false}) =>
    RegistryEntry(
      source: const ContentSource(id: 's1', name: 'S', category: 'duas'),
      licence: ContentLicence(
        id: 'l1',
        sourceId: 's1',
        status: s,
        redistributionAllowed: allowed,
        offlineStorageAllowed: allowed,
      ),
    );

Future<void> _host(
  WidgetTester t, {
  List<DuaCategory> cats = const [],
  List<DuaPack> packs = const [],
  List<RegistryEntry> registry = const [],
  List<DuaEntry> entries = const [],
  Directory? dir,
}) async {
  t.view.physicalSize = const Size(800, 3200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        duaCategoriesProvider.overrideWith((ref) async => cats),
        duaPacksProvider.overrideWith((ref) async => packs),
        contentRegistryProvider.overrideWith((ref) async => registry),
        duaEntriesProvider.overrideWith(
          (ref, category) async =>
              entries.where((e) => e.category == category).toList(),
        ),
        duaSearchProvider.overrideWith(
          (ref, query) async => entries.where((e) =>
              e.title?.toLowerCase().contains(query.toLowerCase()) == true ||
              e.arabic.contains(query) ||
              e.translations.values.any((value) =>
                  value.toLowerCase().contains(query.toLowerCase())) ||
              e.reference?.toLowerCase().contains(query.toLowerCase()) == true
          ).toList(),
        ),
      ],
      child: MaterialApp(home: DuasScreen(importDir: dir)),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('with nothing installed it says so and shows no fake dua', (
    t,
  ) async {
    await _host(t);
    expect(find.text('Your dua library is empty'), findsOneWidget);
    expect(find.textContaining('SYNTHETIC'), findsNothing);
    await t.tap(find.text('My Library'));
    await t.pumpAndSettle();
    expect(find.text('No installed packs'), findsOneWidget);
    await t.tap(find.text('Import'));
    await t.pumpAndSettle();
    expect(find.text('Add an offline dua pack'), findsOneWidget);
  });

  testWidgets('it explains the bundled dua library and licence rule', (t) async {
    await _host(t);
    expect(find.textContaining('Explore Quranic and Prophetic supplications'), findsOneWidget);
    expect(find.text('Search duas'), findsOneWidget);
    await t.tap(find.text('Import'));
    await t.pumpAndSettle();
    expect(find.textContaining('legally permitted'), findsOneWidget);
  });

  testWidgets('search finds a dua by its translation and opens its details', (t) async {
    await _host(t, entries: const [_e1, _e2]);
    await t.enterText(find.byType(TextField).first, 'synthetic english');
    await t.pumpAndSettle();
    expect(find.text('SYN CAT A'), findsNothing);
    expect(find.text('SYNTHETIC ARABIC ONE'), findsOneWidget);
    await t.tap(find.text('SYNTHETIC ARABIC ONE'));
    await t.pumpAndSettle();
    expect(find.text('SYNTHETIC URDU'), findsOneWidget);
    expect(find.text('SYNTHETIC ENGLISH'), findsOneWidget);
  });

  testWidgets('categories are listed with their counts', (t) async {
    await _host(
      t,
      cats: const [DuaCategory('SYN CAT A', 2), DuaCategory('SYN CAT B', 1)],
      packs: [_pack],
    );
    expect(find.text('SYN CAT A'), findsOneWidget);
    expect(find.text('SYN CAT B'), findsOneWidget);
    expect(find.text('2 duas'), findsOneWidget);
    expect(find.text('Your dua library is empty'), findsNothing);
  });

  testWidgets('an unverified licence is shown as not verified', (t) async {
    await _host(
      t,
      cats: const [DuaCategory('SYN CAT A', 2)],
      packs: [_pack],
      registry: [_registry(VerificationStatus.licencePending)],
    );
    await t.tap(find.text('My Library'));
    await t.pumpAndSettle();
    expect(find.text('SYNTHETIC PACK'), findsOneWidget);
    expect(find.textContaining('Licence not verified'), findsOneWidget);
  });

  testWidgets('a fully verified licence is shown as verified', (t) async {
    await _host(
      t,
      cats: const [DuaCategory('SYN CAT A', 2)],
      packs: [_pack],
      registry: [_registry(VerificationStatus.verified, allowed: true)],
    );
    await t.tap(find.text('My Library'));
    await t.pumpAndSettle();
    expect(find.textContaining('Licence verified'), findsOneWidget);
    expect(find.textContaining('not verified'), findsNothing);
  });

  testWidgets('a missing import folder gives an honest note', (t) async {
    await _host(t, dir: Directory('/definitely/not/here'));
    await t.tap(find.text('Import'));
    await t.pumpAndSettle();
    await t.tap(find.text('Import pack files'));
    await t.pumpAndSettle();
    expect(find.textContaining('Import folder not found'), findsOneWidget);
  });

  testWidgets('category, then dua, opens the full detail', (t) async {
    await _host(
      t,
      cats: const [DuaCategory('SYN CAT A', 2)],
      packs: [_pack],
      entries: const [_e1, _e2],
    );
    await t.tap(find.text('SYN CAT A'));
    await t.pumpAndSettle();
    expect(find.text('SYNTHETIC ARABIC ONE'), findsOneWidget);
    expect(find.text('SYNTHETIC TITLE TWO'), findsOneWidget);

    await t.tap(find.text('SYNTHETIC ARABIC ONE'));
    await t.pumpAndSettle();
    expect(find.text('SYNTHETIC ARABIC ONE'), findsOneWidget);
    expect(find.text('SYNTHETIC URDU'), findsOneWidget);
    expect(find.text('SYNTHETIC ENGLISH'), findsOneWidget);
    expect(find.text('synthetic translit'), findsOneWidget);
    expect(find.text('Reference: SYNTHETIC REF'), findsOneWidget);
    expect(find.textContaining('Synthetic Source'), findsOneWidget);
    expect(find.text('SYNTHETIC ATTRIBUTION'), findsOneWidget);

    TextDirection? dir(String s) => t.widget<Text>(find.text(s)).textDirection;
    expect(dir('SYNTHETIC ARABIC ONE'), TextDirection.rtl);
    expect(dir('SYNTHETIC URDU'), TextDirection.rtl);
    expect(dir('SYNTHETIC ENGLISH'), TextDirection.ltr);
  });

  testWidgets('the copy button has a spoken label', (t) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          duaPacksProvider.overrideWith((ref) async => [_pack]),
        ],
        child: const MaterialApp(home: DuaDetailScreen(entry: _e1)),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byTooltip('Copy dua'), findsOneWidget);
  });

  testWidgets('large text does not overflow the detail screen', (t) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final long = 'SYNTHETIC ${'LONG TEXT ' * 40}';
    final entry = DuaEntry(
      packId: 'p1',
      entryId: 'long',
      category: 'SYN CAT A',
      title: 'SYNTHETIC TITLE ${'WORD ' * 20}',
      arabic: long,
      transliteration: long,
      translations: {'ur': long, 'en': long},
      reference: long,
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          duaPacksProvider.overrideWith((ref) async => [_pack]),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: DuaDetailScreen(entry: entry),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
