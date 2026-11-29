import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/app/noor_splash.dart';

void main() {
  for (final size in const [Size(360, 640), Size(1080, 2400)]) {
    testWidgets('splash shows branding without overflow at $size', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(const NoorSplash());
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('نور'), findsOneWidget);
      expect(find.text('A companion for your Quran journey'), findsOneWidget);
      expect(find.text('Works offline · Private by design'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
