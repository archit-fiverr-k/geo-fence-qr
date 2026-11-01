import 'package:flutter/material.dart';

/// Refined modern color system with dark mode tokens, soft slate surfaces,
/// premium indigo/violet gradients, and semantic status accents.
class AppColors {
  AppColors._();

  // ── Brand / Core Accent ───────────────────────────────────────────────────
  static const Color primary = Color(0xFF4F46E5); // Indigo 600
  static const Color primaryLight = Color(0xFF818CF8); // Indigo 400
  static const Color primaryDark = Color(0xFF3730A3); // Indigo 800
  static const Color primaryContainer = Color(0xFFEEF2FF); // Indigo 50
  static const Color primarySubtle = Color(0xFFE0E7FF); // Indigo 100

  static const Color accent = Color(0xFF06B6D4); // Cyan 500
  static const Color accentLight = Color(0xFF67E8F9); // Cyan 300
  static const Color accentContainer = Color(0xFFECFEFF); // Cyan 50
  static const Color secondary = accent;
  static const Color secondaryDark = Color(0xFF0891B2);

  // ── Neutrals & Surfaces (Light) ──────────────────────────────────────────
  static const Color background = Color(0xFFF8FAFC); // Slate 50
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSecondary = Color(0xFFF1F5F9); // Slate 100
  static const Color cardBackground = Color(0xFFFFFFFF);

  // ── Neutrals & Surfaces (Dark) ───────────────────────────────────────────
  static const Color backgroundDark = Color(0xFF0B132B);
  static const Color surfaceDark = Color(0xFF1C2541);
  static const Color cardBackgroundDark = Color(0xFF1E293B);

  // ── Status Tokens ────────────────────────────────────────────────────────
  static const Color success = Color(0xFF10B981); // Emerald 500
  static const Color successLight = Color(0xFFD1FAE5); // Emerald 100
  static const Color successContainer = Color(0xFFECFDF5); // Emerald 50
  static const Color successDark = Color(0xFF047857); // Emerald 700

  static const Color warning = Color(0xFFF59E0B); // Amber 500
  static const Color warningLight = Color(0xFFFEF3C7);
  static const Color warningContainer = Color(0xFFFFFBEB);
  static const Color warningDark = Color(0xFFB45309);

  static const Color error = Color(0xFFEF4444); // Red 500
  static const Color errorLight = Color(0xFFFEE2E2);
  static const Color errorContainer = Color(0xFFFEF2F2);
  static const Color errorDark = Color(0xFFB91C1C);

  static const Color info = Color(0xFF0EA5E9); // Sky 500
  static const Color infoLight = Color(0xFFE0F2FE);
  static const Color infoContainer = Color(0xFFF0F9FF);
  static const Color infoDark = Color(0xFF0369A1);

  // ── Text Hierarchy ───────────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFF0F172A); // Slate 900
  static const Color textSecondary = Color(0xFF475569); // Slate 600
  static const Color textTertiary = Color(0xFF94A3B8); // Slate 400
  static const Color textMuted = Color(0xFFCBD5E1); // Slate 300
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static const Color textOnDark = Color(0xFFF8FAFC);

  // ── Borders & Dividers ───────────────────────────────────────────────────
  static const Color border = Color(0xFFE2E8F0); // Slate 200
  static const Color borderSubtle = Color(0xFFF1F5F9);
  static const Color divider = Color(0xFFF1F5F9);

  // ── Gradients ────────────────────────────────────────────────────────────
  static const List<Color> heroGradient = [
    Color(0xFF4338CA), // Deep Indigo
    Color(0xFF6366F1), // Vibrant Indigo
    Color(0xFF8B5CF6), // Soft Violet
  ];

  static const List<Color> primaryGradient = [
    Color(0xFF4F46E5),
    Color(0xFF6366F1),
  ];

  static const List<Color> successGradient = [
    Color(0xFF10B981),
    Color(0xFF059669),
  ];

  static const List<Color> pulseGradient = [
    Color(0xFF06B6D4),
    Color(0xFF3B82F6),
  ];

  // ── Premium Soft Shadows ──────────────────────────────────────────────────
  static const BoxShadow softShadow = BoxShadow(
    color: Color(0x080F172A),
    blurRadius: 16,
    offset: Offset(0, 4),
  );

  static const BoxShadow cardShadow = BoxShadow(
    color: Color(0x0C0F172A),
    blurRadius: 24,
    spreadRadius: -2,
    offset: Offset(0, 8),
  );

  static const BoxShadow floatingShadow = BoxShadow(
    color: Color(0x184F46E5),
    blurRadius: 28,
    offset: Offset(0, 10),
  );

  static const BoxShadow glowSuccess = BoxShadow(
    color: Color(0x3310B981),
    blurRadius: 20,
    offset: Offset(0, 6),
  );

  // ── Shadow Color Aliases ──────────────────────────────────────────────────
  static Color shadowPrimary = primary.withValues(alpha: 0.25);
  static Color shadowCard = const Color(0xFF0F172A).withValues(alpha: 0.08);
  static Color shadowDark = const Color(0xFF0F172A).withValues(alpha: 0.12);
}
