import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/features/quran/data/quran_models.dart';
import 'package:noor/features/quran/data/quran_providers.dart';
import 'package:noor/features/wallpaper_studio/presentation/wallpaper_studio_screen.dart';

void main() {
  testWidgets('the debug hadith button is shown in debug mode', (tester) async {
    expect(kDebugMode, isTrue);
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
    expect(
      find.text('DEBUG: publish test hadith', skipOffstage: false),
      findsOneWidget,
    );
  });
}
