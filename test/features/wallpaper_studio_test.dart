import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/features/quran/data/quran_models.dart';
import 'package:noor/features/quran/data/quran_providers.dart';
import 'package:noor/features/wallpaper_studio/presentation/wallpaper_studio_screen.dart';

Widget _host(WidgetTester tester, {required List<Ayah> ayahs}) {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  return ProviderScope(
    overrides: [
      surahAyahsProvider.overrideWith((ref, surah) async => ayahs),
      bismillahProvider.overrideWith((ref) async => 'BISM'),
    ],
    child: const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: WallpaperStudioScreen(),
    ),
  );
}

void main() {
  testWidgets('shows the stored ayah and its reference, and steps ayah', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        tester,
        ayahs: const [
          Ayah(surah: 1, number: 1, text: 'one'),
          Ayah(surah: 1, number: 2, text: 'two'),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('one'), findsOneWidget);
    expect(find.text('1:1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ayah-next')));
    await tester.pumpAndSettle();
    expect(find.text('two'), findsOneWidget);
    expect(find.text('1:2'), findsOneWidget);
  });

  testWidgets('without Quran text it says so and cannot save', (tester) async {
    await tester.pumpWidget(_host(tester, ayahs: const []));
    await tester.pumpAndSettle();
    expect(find.textContaining('not installed'), findsOneWidget);
    final actions = tester.widgetList<FilledButton>(find.byType(FilledButton));
    expect(actions, isNotEmpty);
    for (final b in actions) {
      expect(b.onPressed, isNull);
    }
    final set = tester.widget<OutlinedButton>(find.byType(OutlinedButton));
    expect(set.onPressed, isNull);
  });
}
