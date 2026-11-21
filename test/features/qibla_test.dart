import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/qibla/data/qibla_providers.dart';
import 'package:noor/features/qibla/presentation/qibla_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _saved = {'prayer.lat': 31.5204, 'prayer.lon': 74.3587};

Future<Widget> _host(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  Stream<double?>? heading,
}) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(p),
      compassHeadingProvider.overrideWith(
        (ref) => heading ?? Stream<double?>.value(0),
      ),
    ],
    child: const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: QiblaScreen(),
    ),
  );
}

void main() {
  test('bearing matches the sample value in the adhan_dart documentation', () {
    expect(qiblaBearing(-39.231, 12.412), closeTo(28.016, 0.01));
  });

  test('bearing from Lahore is roughly west, slightly south of west', () {
    expect(qiblaBearing(31.5204, 74.3587), inInclusiveRange(250, 270));
  });

  testWidgets('without a saved location it asks for one', (tester) async {
    await tester.pumpWidget(await _host(tester));
    await tester.pumpAndSettle();
    expect(find.textContaining('Set your location in Prayer'), findsOneWidget);
    expect(find.text('Open Prayer'), findsOneWidget);
    expect(find.text('Qibla direction'), findsNothing);
  });

  testWidgets('with a location and a compass it shows the bearing', (
    tester,
  ) async {
    final q = qiblaBearing(31.5204, 74.3587);
    await tester.pumpWidget(
      await _host(tester, prefs: _saved, heading: Stream.value(90)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Qibla direction'), findsOneWidget);
    expect(find.text('${q.round()}°'), findsOneWidget);
    expect(find.textContaining('figure-eight'), findsOneWidget);
    expect(find.text('You are facing the Qibla'), findsNothing);
  });

  testWidgets('facing the Qibla says so', (tester) async {
    final q = qiblaBearing(31.5204, 74.3587);
    await tester.pumpWidget(
      await _host(tester, prefs: _saved, heading: Stream.value(q)),
    );
    await tester.pumpAndSettle();
    expect(find.text('You are facing the Qibla'), findsOneWidget);
  });

  testWidgets('no compass sensor shows the bearing and a fixed dial', (
    tester,
  ) async {
    final q = qiblaBearing(31.5204, 74.3587);
    await tester.pumpWidget(
      await _host(tester, prefs: _saved, heading: Stream.value(null)),
    );
    await tester.pumpAndSettle();
    expect(find.text('${q.round()}°'), findsOneWidget);
    expect(find.textContaining('no compass sensor'), findsOneWidget);
    expect(find.textContaining('does not move'), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
  });
}
