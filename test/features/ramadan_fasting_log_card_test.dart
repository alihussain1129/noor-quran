import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/more/presentation/ramadan_fasting_log_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('fasting check-in and private note save locally by date', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final day = DateTime(2027, 2, 8);
    Widget host() => ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        home: Scaffold(body: RamadanFastingLogCard(day: day)),
      ),
    );

    await t.pumpWidget(host());
    expect(find.text('My fasting check-in'), findsOneWidget);
    expect(prefs.getString('ramadan.fast.status.20270208'), isNull);

    await t.tap(find.byType(DropdownButtonFormField<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Fast completed').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Read a little Quran after Fajr');
    await t.pumpAndSettle();

    expect(prefs.getString('ramadan.fast.status.20270208'), 'completed');
    expect(
      prefs.getString('ramadan.fast.note.20270208'),
      'Read a little Quran after Fajr',
    );
  });
}
