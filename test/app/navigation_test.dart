import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/app/app.dart';

void main() {
  testWidgets('shows five bottom destinations and starts on Home', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: NoorApp()));
    await tester.pumpAndSettle();

    for (final label in ['Home', 'Prayer', 'Wallpaper', 'Quran', 'More']) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('Your Daily Light.'), findsOneWidget);
  });

  testWidgets('switches tabs', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: NoorApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Quran').last);
    await tester.pumpAndSettle();
    expect(find.text('Planned for M3'), findsOneWidget);
  });

  testWidgets('theme switcher changes theme mode', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: NoorApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('More').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}
