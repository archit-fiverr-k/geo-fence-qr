import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Astryx Neutral's phone type scale (base 16, ratio 1.1736), in its own
/// Figtree. The font ships in the app, so nothing is fetched on a weak campus connection.
class AppText {
  AppText._();

  static const String family = 'Figtree';

  static const _tabular = [FontFeature.tabularFigures()];

  /// heading-1
  static const TextStyle pageTitle = TextStyle(
    fontFamily: family, letterSpacing: 0, fontSize: 26, height: 32 / 26, fontWeight: FontWeight.w600, color: AppColors.ink,
  );

  /// heading-2: app bar titles
  static const TextStyle screenTitle = TextStyle(
    fontFamily: family, letterSpacing: 0, fontSize: 22, height: 28 / 22, fontWeight: FontWeight.w600, color: AppColors.ink,
  );

  /// heading-3
  static const TextStyle title = TextStyle(
    fontFamily: family, letterSpacing: 0, fontSize: 19, height: 24 / 19, fontWeight: FontWeight.w700, color: AppColors.ink,
  );

  /// Emphasised body: row titles
  static const TextStyle heading = TextStyle(
    fontFamily: family, letterSpacing: 0, fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w600, color: AppColors.ink,
  );
  static const TextStyle body = TextStyle(
    fontFamily: family, letterSpacing: 0, fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w400, color: AppColors.ink,
  );

  /// supporting
  static const TextStyle bodyMuted = TextStyle(
    fontFamily: family, letterSpacing: 0, fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w400, color: AppColors.inkMuted,
  );
  static const TextStyle label = TextStyle(
    fontFamily: family, letterSpacing: 0, fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w500, color: AppColors.inkMuted,
  );
  static const TextStyle small = TextStyle(
    fontFamily: family, letterSpacing: 0, fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w400, color: AppColors.inkMuted,
  );
  static const TextStyle sectionLabel = TextStyle(
    fontFamily: family, letterSpacing: 0, fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w600, color: AppColors.inkMuted,
  );

  /// Times, counts and roll numbers line up in columns.
  static const TextStyle mono = TextStyle(
    fontFamily: family, letterSpacing: 0, fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w400, color: AppColors.inkMuted, fontFeatures: _tabular,
  );

  /// display-2
  static const TextStyle figure = TextStyle(
    fontFamily: family, letterSpacing: 0, fontSize: 36, height: 44 / 36, fontWeight: FontWeight.w500, color: AppColors.ink, fontFeatures: _tabular,
  );
}
