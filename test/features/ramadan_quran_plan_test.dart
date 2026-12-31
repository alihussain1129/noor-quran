import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/more/presentation/ramadan_last_ten_nights_card.dart';
import 'package:noor/features/more/presentation/ramadan_quran_plan_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Quran plan saves target and completed juz locally', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(
      ProviderScope(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
        child: const MaterialApp(
          home: Scaffold(
            body: RamadanQuranPlanCard(dayNumber: 10, ramadanLength: 30),
          ),
        ),
      ),
    );

    expect(find.text('0 of 30 juz completed'), findsOneWidget);
    await t.tap(find.byIcon(Icons.add_circle_outline_rounded));
    await t.pumpAndSettle();
    expect(find.text('1 of 30 juz completed'), findsOneWidget);
    expect(prefs.getInt('ramadan.quran.completedJuz'), 1);

    await t.tap(find.byType(DropdownButton<int>));
    await t.pumpAndSettle();
    await t.tap(find.text('2 khatams').last);
    await t.pumpAndSettle();
    expect(find.text('1 of 60 juz completed'), findsOneWidget);
    expect(prefs.getInt('ramadan.quran.targetKhatams'), 2);
  });

  testWidgets('last ten nights guide includes the dua and source labels', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: RamadanLastTenNightsCard()),
      ),
    );

    expect(find.text('The last ten nights'), findsOneWidget);
    expect(find.textContaining('Allahumma innaka'), findsOneWidget);
    expect(find.textContaining('Jami‘ at-Tirmidhi 3513'), findsOneWidget);
    expect(find.textContaining('Sahih al-Bukhari 2017'), findsOneWidget);
  });
}
