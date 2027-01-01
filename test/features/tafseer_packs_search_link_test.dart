import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:noor/core/content/content_providers.dart';
import 'package:noor/features/more/presentation/tafseer_packs_screen.dart';
import 'package:noor/features/quran/data/tafseer_providers.dart';

void main() {
  testWidgets('the Search tafseer button opens /quran/tafseer-search', (
    t,
  ) async {
    t.view.physicalSize = const Size(800, 3200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const TafseerPacksScreen()),
        GoRoute(
          path: '/quran/tafseer-search',
          builder: (_, _) => const Scaffold(body: Text('SEARCH-STUB')),
        ),
      ],
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          tafseerPacksProvider.overrideWith((ref) async => []),
          contentRegistryProvider.overrideWith((ref) async => []),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('SEARCH-STUB'), findsNothing);
    await t.tap(find.text('Search tafseer'));
    await t.pumpAndSettle();
    expect(find.text('SEARCH-STUB'), findsOneWidget);
  });
}
