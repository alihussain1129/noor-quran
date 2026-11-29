import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/presentation/live_destination_sheet.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    void Function(LockFallbackChoice) onResult,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async =>
                    onResult(await showLiveLockFallbackNotice(context)),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('labels the static option honestly', (t) async {
    await open(t, (_) {});
    expect(find.textContaining('Static image (not live)'), findsOneWidget);
  });

  testWidgets('cancel changes nothing', (t) async {
    LockFallbackChoice? r;
    await open(t, (v) => r = v);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(r, LockFallbackChoice.cancel);
  });

  testWidgets('static lock choice', (t) async {
    LockFallbackChoice? r;
    await open(t, (v) => r = v);
    await t.tap(find.text('Set static lock image'));
    await t.pumpAndSettle();
    expect(r, LockFallbackChoice.staticLock);
  });
}
