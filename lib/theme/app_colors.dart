import 'package:flutter/material.dart';

/// Colour tokens from Astryx (Meta's open source design system, MIT), Neutral
/// theme, light mode. Each constant names the Astryx token it carries.
/// https://github.com/facebook/astryx/tree/main/packages/themes/neutral
class AppColors {
  AppColors._();

  // Neutrals
  static const Color canvas = Color(0xFFF1F1F1); // background-body
  static const Color surface = Color(0xFFFFFFFF); // background-surface, background-card
  static const Color sunken = Color(0x0F000000); // neutral: secondary buttons, tracks
  static const Color line = Color(0x14000000); // border
  static const Color lineStrong = Color(0xFFD4D4D4); // border-control, skeleton
  static const Color pressed = Color(0x1A000000); // overlay-pressed

  static const Color ink = Color(0xFF000000); // text-primary
  static const Color inkMuted = Color(0xFF474747); // text-secondary
  static const Color inkFaint = Color(0xFF6A6A6A); // icon-secondary (4.8:1 on canvas)

  // Accent: Neutral's accent is near-black, so colour is left to status.
  static const Color brand = Color(0xFF1B1B1B); // accent
  static const Color onBrand = Color(0xFFFFFFFF); // on-accent
  static const Color brandTint = Color(0x0E000000); // accent-muted

  // Status. The plain name is the text colour on a surface, "Tint" the muted
  // fill, "on…Tint" the text and icons on that fill.
  static const Color info = Color(0xFF0067CE);
  static const Color infoTint = Color(0xFFB9D7FF);
  static const Color onInfoTint = Color(0xFF003978);
  static const Color present = Color(0xFF2F7D33);
  static const Color presentTint = Color(0xFFBCE0BB);
  static const Color onPresentTint = Color(0xFF00490B);
  static const Color absent = Color(0xFFC0262C);
  static const Color absentTint = Color(0xFFFFC4BE);
  static const Color onAbsentTint = Color(0xFF76000C);
  static const Color open = Color(0xFF836700);
  static const Color openTint = Color(0xFFFAE19E);
  static const Color onOpenTint = Color(0xFF4B3900);
  static const Color neutralTint = Color(0xFFE2E2E2); // background-gray
}
