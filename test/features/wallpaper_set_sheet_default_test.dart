import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/features/quran/data/quran_models.dart';
import 'package:noor/features/quran/data/quran_providers.dart';
import 'package:noor/features/wallpaper_studio/presentation/wallpaper_studio_screen.dart';

void main() {
  testWidgets('Lock screen is first and marked as the default', (tester) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          surahAyahsProvider.overrideWith(
            (ref, surah) async => const [
              Ayah(surah: 1, number: 1, text: 'one'),
            ],
          ),
          bismillahProvider.overrideWith((ref) async => 'BISM'),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WallpaperStudioScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set as wallpaper'));
    await tester.pumpAndSettle();

    final lockY = tester.getTopLeft(find.text('Lock screen')).dy;
    final homeY = tester.getTopLeft(find.text('Home screen')).dy;
    final bothY = tester.getTopLeft(find.text('Home and lock screen')).dy;
    expect(lockY, lessThan(homeY));
    expect(homeY, lessThan(bothY));

    final lockTile = tester.widget<ListTile>(
      find.widgetWithText(ListTile, 'Lock screen'),
    );
    final homeTile = tester.widget<ListTile>(
      find.widgetWithText(ListTile, 'Home screen'),
    );
    expect(lockTile.selected, isTrue);
    expect(homeTile.selected, isFalse);
  });
}
