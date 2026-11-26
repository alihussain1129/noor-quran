import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor/features/more/presentation/welcome_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('welcome completion is persisted and navigates into Noor', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final router = GoRouter(
      initialLocation: '/welcome',
      routes: [
        GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Text('Noor home')),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(find.text('Welcome to Noor'), findsOneWidget);
    expect(find.text('Developed by Ali Hussain'), findsNothing);
    final getStarted = find.text('Get started');
    await tester.ensureVisible(getStarted);
    await tester.pumpAndSettle();
    await tester.tap(getStarted);
    await tester.pumpAndSettle();
    expect(find.text('Noor home'), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'noor_welcome_completed_v1',
      ),
      isTrue,
    );
  });
}
