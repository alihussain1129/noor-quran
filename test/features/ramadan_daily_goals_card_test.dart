import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/more/presentation/ramadan_daily_goals_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('daily goals save locally and restore for the same day', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final day = DateTime(2027, 2, 8);
    Widget host() => ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: MaterialApp(home: Scaffold(body: RamadanDailyGoalsCard(day: day))),
    );

    await t.pumpWidget(host());
    expect(find.text('My goals for today'), findsOneWidget);
    expect(find.text('0 of 6'), findsOneWidget);
    await t.tap(find.text('Read or listen to Quran'));
    await t.pumpAndSettle();
    expect(find.text('1 of 6'), findsOneWidget);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(host());
    expect(find.text('1 of 6'), findsOneWidget);
    expect(
      prefs.getBool('ramadan.goal.20270208.quran'),
      isTrue,
    );
  });
}
