import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/content_models.dart';
import 'package:noor/core/content/content_providers.dart';
import 'package:noor/features/more/presentation/tafseer_packs_screen.dart';
import 'package:noor/features/quran/data/tafseer_providers.dart';

const _pack = TafseerPack(
  id: 'p1',
  sourceId: 's1',
  language: 'ur',
  isRtl: true,
  title: 'TEST PACK',
  author: 'Test Author',
  textFormat: 'plain',
);

RegistryEntry _entry(VerificationStatus s, {bool allowed = false}) =>
    RegistryEntry(
      source: const ContentSource(id: 's1', name: 'S', category: 'tafseer'),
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
  List<TafseerPack> packs = const [],
  List<RegistryEntry> registry = const [],
  Directory? dir,
}) async {
  t.view.physicalSize = const Size(800, 3200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        tafseerPacksProvider.overrideWith((ref) async => packs),
        contentRegistryProvider.overrideWith((ref) async => registry),
      ],
      child: MaterialApp(home: TafseerPacksScreen(importDir: dir)),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('with nothing installed it says so and offers no fake pack', (
    t,
  ) async {
    await _host(t);
    expect(find.text('No tafseer pack is installed.'), findsOneWidget);
    expect(find.text('TEST PACK'), findsNothing);
    expect(find.text('Install from import folder'), findsOneWidget);
  });

  testWidgets('it says Noor includes no tafseer and the release rule', (
    t,
  ) async {
    await _host(t);
    expect(find.textContaining('does not include any tafseer'), findsOneWidget);
    expect(find.textContaining('In release builds'), findsOneWidget);
  });

  testWidgets('an unverified licence is shown as not verified', (t) async {
    await _host(
      t,
      packs: [_pack],
      registry: [_entry(VerificationStatus.licencePending)],
    );
    expect(find.text('TEST PACK'), findsOneWidget);
    expect(find.textContaining('Licence not verified'), findsOneWidget);
  });

  testWidgets('a verified licence with both permissions is shown as verified', (
    t,
  ) async {
    await _host(
      t,
      packs: [_pack],
      registry: [_entry(VerificationStatus.verified, allowed: true)],
    );
    expect(find.textContaining('Licence verified'), findsOneWidget);
    expect(find.textContaining('not verified'), findsNothing);
  });

  testWidgets('a pack with no registry row is shown as unknown', (t) async {
    await _host(t, packs: [_pack]);
    expect(find.textContaining('Licence status unknown'), findsOneWidget);
  });

  testWidgets('a missing import folder gives an honest message', (t) async {
    await _host(t, dir: Directory('/tmp/noor_no_such_folder_xyz'));
    await t.tap(find.text('Install from import folder'));
    await t.pump();
    expect(find.textContaining('Import folder not found'), findsOneWidget);
  });
}
