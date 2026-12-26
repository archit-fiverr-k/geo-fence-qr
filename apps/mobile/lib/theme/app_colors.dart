import 'package:flutter/material.dart';

/// Colour tokens. One accent colour; everything else is neutral or carries a
/// meaning (present / absent / open). Text colours meet WCAG AA on [surface]
/// and [canvas].
class AppColors {
  AppColors._();

  // Neutrals
  static const Color canvas = Color(0xFFF6F5F2); // page background (paper)
  static const Color surface = Color(0xFFFFFFFF); // cards, sheets, app bar
  static const Color sunken = Color(0xFFEFEDE8); // inputs at rest, track backgrounds
  static const Color line = Color(0xFFE2DFD8); // hairline borders, dividers
  static const Color lineStrong = Color(0xFFC9C5BC);

  static const Color ink = Color(0xFF15191F); // primary text
  static const Color inkMuted = Color(0xFF4D5560); // secondary text (8.0:1)
  static const Color inkFaint = Color(0xFF6A717C); // tertiary text (4.9:1)

  // Accent
  static const Color brand = Color(0xFF1C4F8A);
  static const Color brandPressed = Color(0xFF153D6B);
  static const Color brandTint = Color(0xFFE7EEF7);

  // Meaning
  static const Color present = Color(0xFF1A7A47);
  static const Color presentTint = Color(0xFFE4F2EA);
  static const Color absent = Color(0xFFB3261E);
  static const Color absentTint = Color(0xFFFAE9E7);
  static const Color open = Color(0xFF8F5200);
  static const Color openTint = Color(0xFFFCF0D9);
}
