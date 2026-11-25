import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/app/app.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/quran_models.dart';
import 'package:noor/features/quran/data/quran_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpNoor(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({'onboarding.completed': true});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: const NoorApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows five bottom destinations and starts on Home', (
    tester,
  ) async {
    await pumpNoor(tester);
    for (final label in ['Home', 'Prayer', 'Wallpaper', 'Quran', 'More']) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('Your Daily Light.'), findsOneWidget);
  });

  testWidgets('switches tabs', (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding.completed': true});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          surahListProvider.overrideWith(
            (ref) async => const [SurahInfo(number: 1, ayahCount: 7)],
          ),
        ],
        child: const NoorApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quran').last);
    await tester.pumpAndSettle();
    expect(find.text('Al-Faatiha · The Opening'), findsOneWidget);
    expect(find.text('7 verses'), findsOneWidget);
  });

  testWidgets('theme switcher changes theme mode', (tester) async {
    await pumpNoor(tester);
    await tester.tap(find.text('More').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });

  testWidgets('language switcher changes labels to Urdu', (tester) async {
    await pumpNoor(tester);
    await tester.tap(find.text('More').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('اردو'));
    await tester.pumpAndSettle();
    expect(find.text('ہوم'), findsWidgets);
  });

  testWidgets('theme choice is saved', (tester) async {
    await pumpNoor(tester);
    await tester.tap(find.text('More').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'light');
  });
}
