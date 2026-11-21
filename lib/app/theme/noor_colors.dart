import 'package:flutter/material.dart';

/// Centralised Noor colour tokens. Never hard-code colours elsewhere.
abstract final class NoorColors {
  static const Color emerald = Color(0xFF125352);
  static const Color aqua = Color(0xFF55D6C2);
  static const Color ivory = Color(0xFFF7F5EF);
  static const Color night = Color(0xFF101C1B);
  static const Color gold = Color(0xFFC6A66B);
  static const Color deepGreen = Color(0xFF092D2D);

  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFEDEBE3);
  static const Color darkSurface = Color(0xFF16292A);
  static const Color darkSurfaceAlt = Color(0xFF1D3536);

  static const Color lightText = Color(0xFF0E2625);
  static const Color darkText = Color(0xFFEAF3F0);
  static const Color lightMuted = Color(0xFF5B7471);
  static const Color darkMuted = Color(0xFF93AEAA);

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [emerald, deepGreen],
  );
}
