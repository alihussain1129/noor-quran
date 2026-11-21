import 'package:flutter/material.dart';

abstract final class NoorSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

abstract final class NoorRadius {
  static const double card = 24;
  static const double chip = 14;
}

abstract final class NoorShadows {
  static List<BoxShadow> soft(Brightness b) => [
    BoxShadow(
      color: const Color(0xFF092D2D)
          .withValues(alpha: b == Brightness.light ? 0.10 : 0.45),
      blurRadius: 24,
      offset: const Offset(0, 10),
    ),
  ];

  static List<BoxShadow> glow() => [
    BoxShadow(
      color: const Color(0xFF55D6C2).withValues(alpha: 0.28),
      blurRadius: 30,
      spreadRadius: -4,
      offset: const Offset(0, 12),
    ),
  ];
}

abstract final class NoorMotion {
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration normal = Duration(milliseconds: 320);
  static const Curve curve = Curves.easeOutCubic;
}
