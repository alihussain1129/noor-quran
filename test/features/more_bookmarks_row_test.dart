import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/more/presentation/more_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('More keeps Quran bookmarks out of the general settings hub', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    t.view.physicalSize = const Size(800, 3200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    await t.pumpWidget(
      ProviderScope(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MoreScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Bookmarks'), findsNothing);
    expect(find.text('Quran tools'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
