import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Type scale on the platform font (Roboto on Android, SF on iOS). No web
/// fonts: the app must render instantly on a weak campus connection.
class AppText {
  AppText._();

  static const _tabular = [FontFeature.tabularFigures()];

  static const TextStyle pageTitle = TextStyle(
    fontSize: 24, height: 1.25, fontWeight: FontWeight.w600, color: AppColors.ink, letterSpacing: -0.2,
  );
  static const TextStyle title = TextStyle(
    fontSize: 18, height: 1.3, fontWeight: FontWeight.w600, color: AppColors.ink,
  );
  static const TextStyle heading = TextStyle(
    fontSize: 16, height: 1.35, fontWeight: FontWeight.w600, color: AppColors.ink,
  );
  static const TextStyle body = TextStyle(
    fontSize: 15, height: 1.45, fontWeight: FontWeight.w400, color: AppColors.ink,
  );
  static const TextStyle bodyMuted = TextStyle(
    fontSize: 14, height: 1.45, fontWeight: FontWeight.w400, color: AppColors.inkMuted,
  );
  static const TextStyle label = TextStyle(
    fontSize: 13, height: 1.35, fontWeight: FontWeight.w500, color: AppColors.inkMuted,
  );
  static const TextStyle small = TextStyle(
    fontSize: 12, height: 1.35, fontWeight: FontWeight.w500, color: AppColors.inkFaint,
  );
  static const TextStyle sectionLabel = TextStyle(
    fontSize: 13, height: 1.3, fontWeight: FontWeight.w600, color: AppColors.inkMuted,
  );

  /// Times, counts and roll numbers line up in columns.
  static const TextStyle mono = TextStyle(
    fontSize: 14, height: 1.35, fontWeight: FontWeight.w500, color: AppColors.inkMuted, fontFeatures: _tabular,
  );
  static const TextStyle figure = TextStyle(
    fontSize: 32, height: 1.1, fontWeight: FontWeight.w600, color: AppColors.ink, fontFeatures: _tabular, letterSpacing: -0.5,
  );
}
