import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/more/presentation/more_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('More screen exposes the simplified sections and preferences', (t) async {
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    t.view.physicalSize = const Size(800, 3200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [sharedPrefsProvider.overrideWithValue(p)],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MoreScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('Worship & learning'), findsOneWidget);
    expect(find.text('Quran tools'), findsOneWidget);
    expect(find.text('Reading plan'), findsOneWidget);
    expect(find.text('Storage & downloads'), findsOneWidget);
    expect(find.text('Backup & restore'), findsOneWidget);
    expect(find.text('Search all content'), findsOneWidget);
    expect(find.text('Audio library'), findsNothing);
    expect(find.text('Family preferences'), findsNothing);
    expect(find.text('Bookmarks'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
