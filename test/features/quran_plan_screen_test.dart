import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/more/presentation/quran_plan_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('reading progress, daily history and target date persist', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(
      ProviderScope(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          home: QuranPlanScreen(today: DateTime(2026, 12, 28)),
        ),
      ),
    );

    expect(find.text('0 / 604 pages'), findsOneWidget);
    expect(find.text('20 pages'), findsOneWidget);
    await t.tap(find.text('+5 pages'));
    await t.pumpAndSettle();

    expect(find.text('5 / 604 pages'), findsOneWidget);
    expect(find.text('5 pages'), findsWidgets);
    expect(prefs.getInt('quran.plan.completedPages'), 5);
    expect(prefs.getString('quran.plan.dailyPages'), contains('2026-12-28'));
  });

  testWidgets('progress never exceeds 604 pages', (t) async {
    SharedPreferences.setMockInitialValues({
      'quran.plan.completedPages': 603,
    });
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(
      ProviderScope(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          home: QuranPlanScreen(today: DateTime(2026, 12, 28)),
        ),
      ),
    );

    await t.tap(find.text('+5 pages'));
    await t.pumpAndSettle();
    expect(find.text('604 / 604 pages'), findsOneWidget);
    expect(prefs.getInt('quran.plan.completedPages'), 604);
    expect(find.textContaining('0 pages left'), findsOneWidget);
  });
}
