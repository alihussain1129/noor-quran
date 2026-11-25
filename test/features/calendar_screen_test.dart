import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/features/more/data/islamic_calendar.dart';
import 'package:noor/features/more/presentation/calendar_screen.dart';

class _Offset extends HijriOffsetNotifier {
  @override
  int build() => 0;

  @override
  Future<void> set(int value) async {
    state = value.clamp(-1, 1).toInt();
  }
}

Future<void> _show(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [hijriOffsetProvider.overrideWith(_Offset.new)],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CalendarScreen(today: DateTime(2026, 11, 25)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows today in the Hijri calendar and the next events', (
    tester,
  ) async {
    await _show(tester);
    expect(find.text('14 Jumada al-akhirah 1448 AH'), findsOneWidget);
    expect(find.text('Wednesday, 25 November 2026'), findsOneWidget);
    expect(find.text('Upcoming dates'), findsOneWidget);
    expect(find.text('First day of Ramadan'), findsOneWidget);
    expect(find.text('In 75 days'), findsOneWidget);
    expect(find.text('In 105 days'), findsOneWidget);
  });

  testWidgets('month arrows leave today and Back to today returns', (
    tester,
  ) async {
    await _show(tester);
    expect(find.text('Back to today'), findsNothing);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('Back to today'), findsOneWidget);
    expect(find.text('Jumada al-akhirah'), findsNothing);
    await tester.tap(find.text('Back to today'));
    await tester.pumpAndSettle();
    expect(find.text('Back to today'), findsNothing);
    expect(find.text('Jumada al-akhirah'), findsOneWidget);
  });

  testWidgets('tapping a day shows its date and tapping again hides it', (
    tester,
  ) async {
    await _show(tester);
    expect(find.text('Tap a day to see its date'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hijri-day-20')));
    await tester.pumpAndSettle();
    expect(find.text('Tuesday, 1 December 2026'), findsOneWidget);
    expect(find.text('20 Jumada al-akhirah 1448 AH'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hijri-day-20')));
    await tester.pumpAndSettle();
    expect(find.text('Tuesday, 1 December 2026'), findsNothing);
  });

  testWidgets('the moon-sighting buttons change the date and say so', (
    tester,
  ) async {
    await _show(tester);
    expect(find.text('Adjusted by +1 day'), findsNothing);
    await tester.tap(find.text('+1 day'));
    await tester.pumpAndSettle();
    expect(find.text('Adjusted by +1 day'), findsOneWidget);
    expect(find.text('14 Jumada al-akhirah 1448 AH'), findsNothing);
  });
}
