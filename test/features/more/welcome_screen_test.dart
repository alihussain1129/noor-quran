import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor/features/more/presentation/welcome_screen.dart';
import 'package:noor/features/more/presentation/creator_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Next opens My Info and does not mark welcome as completed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final router = GoRouter(
      initialLocation: '/welcome',
      routes: [
        GoRoute(
          path: '/welcome',
          builder: (_, _) => const WelcomeScreen(),
          routes: [
            GoRoute(path: 'creator', builder: (_, _) => const CreatorScreen()),
            GoRoute(
              path: 'info',
              builder: (_, _) => const Scaffold(body: Text('My Info page')),
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Noor'), findsOneWidget);
    expect(find.text('Developed by Ali Hussain'), findsNothing);
    expect(find.text('Discover Noor'), findsOneWidget);

    await tester.tap(find.byKey(const Key('onb-next')));
    await tester.pumpAndSettle();
    expect(find.text('About the Creator'), findsOneWidget);
    expect(find.text('ALI HUSSAIN'), findsOneWidget);
    expect(find.text('My Info page'), findsNothing);
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'noor_welcome_completed_v1',
      ),
      isNull,
    );
  });

  testWidgets('Welcome lists only the six real features, without overflow', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final router = GoRouter(
      initialLocation: '/welcome',
      routes: [
        GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    for (final t in const [
      'The Holy Quran',
      'Tarjuma',
      'Tafseer',
      'Hadith',
      'Prayer',
      'Noor Wallpaper',
    ]) {
      expect(find.text(t), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}
