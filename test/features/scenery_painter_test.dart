import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/presentation/scenery_painter.dart';

void main() {
  testWidgets('every scene paints without errors', (tester) async {
    for (final kind in SceneryKind.values) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 360,
            height: 800,
            child: CustomPaint(painter: SceneryPainter(kind)),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: kind.name);
    }
  });

  testWidgets('every scene renders a valid PNG', (tester) async {
    await tester.runAsync(() async {
      for (final kind in SceneryKind.values) {
        final bytes = await renderSceneryPng(kind, width: 108, height: 240);
        expect(bytes.length, greaterThan(200), reason: kind.name);
        expect(bytes.sublist(0, 4), [137, 80, 78, 71], reason: kind.name);
      }
    });
  });

  test('every scene has a label', () {
    for (final kind in SceneryKind.values) {
      expect(kind.label, isNotEmpty);
    }
  });
}
