import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';

/// Material widgets dressed in Astryx Neutral tokens (see [AppColors]).
class AppTheme {
  AppTheme._();

  static const double radius = 12; // radius-container
  static const double controlRadius = 10; // radius-element
  static const double innerRadius = 6; // radius-inner
  static const double pageRadius = 28; // radius-page

  /// shadow-med: only for things that float over the page.
  static const List<BoxShadow> floating = [
    BoxShadow(color: Color(0x0D000000), blurRadius: 4, offset: Offset(0, 2)),
    BoxShadow(color: Color(0x1A000000), blurRadius: 12, offset: Offset(0, 4)),
  ];

  static const _buttonText = TextStyle(fontFamily: AppText.family, fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w500);
  static final _controlShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(controlRadius));

  /// Astryx dims disabled controls to half strength instead of recolouring them.
  static ButtonStyle _button({required Color bg, required Color fg, required Color overlay, double minWidth = 64}) => ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? bg.withValues(alpha: bg.a * 0.5) : bg,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? fg.withValues(alpha: 0.5) : fg,
        ),
        overlayColor: WidgetStatePropertyAll(overlay),
        elevation: const WidgetStatePropertyAll(0),
        minimumSize: WidgetStatePropertyAll(Size(minWidth, 44)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
        side: const WidgetStatePropertyAll(BorderSide.none),
        shape: WidgetStatePropertyAll(_controlShape),
        textStyle: const WidgetStatePropertyAll(_buttonText),
        animationDuration: const Duration(milliseconds: 125),
      );

  static final ButtonStyle primary = _button(bg: AppColors.brand, fg: AppColors.onBrand, overlay: const Color(0x33FFFFFF));
  static final ButtonStyle secondary = _button(bg: AppColors.sunken, fg: AppColors.ink, overlay: AppColors.pressed);
  static final ButtonStyle ghost = _button(bg: Colors.transparent, fg: AppColors.ink, overlay: AppColors.pressed, minWidth: 48);
  static final ButtonStyle destructive =
      _button(bg: AppColors.absentTint, fg: AppColors.onAbsentTint, overlay: AppColors.pressed);

  static OutlineInputBorder _inputBorder(Color color, [double width = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(controlRadius),
        borderSide: BorderSide(color: color, width: width),
      );

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
    ).copyWith(
      primary: AppColors.brand,
      onPrimary: AppColors.onBrand,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.inkMuted,
      outline: AppColors.lineStrong,
      outlineVariant: AppColors.line,
      error: AppColors.absent,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: AppText.family,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.canvas,
      splashFactory: NoSplash.splashFactory,
      highlightColor: AppColors.pressed,
      dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1, space: 1),
      textTheme: const TextTheme(
        headlineSmall: AppText.pageTitle,
        titleLarge: AppText.screenTitle,
        titleMedium: AppText.heading,
        bodyLarge: AppText.body,
        bodyMedium: AppText.body,
        bodySmall: AppText.bodyMuted,
        labelLarge: _buttonText,
        labelMedium: AppText.label,
        labelSmall: AppText.small,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.canvas,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppText.screenTitle,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: primary),
      outlinedButtonTheme: OutlinedButtonThemeData(style: secondary),
      textButtonTheme: TextButtonThemeData(style: ghost),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        hintStyle: AppText.body.copyWith(color: AppColors.inkFaint),
        errorStyle: AppText.small.copyWith(color: AppColors.absent),
        border: _inputBorder(AppColors.lineStrong),
        enabledBorder: _inputBorder(AppColors.lineStrong),
        disabledBorder: _inputBorder(AppColors.line),
        focusedBorder: _inputBorder(AppColors.brand, 2),
        errorBorder: _inputBorder(AppColors.absent),
        focusedErrorBorder: _inputBorder(AppColors.absent, 2),
      ),
      chipTheme: ChipThemeData(
        color: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.brand : AppColors.surface,
        ),
        side: const BorderSide(color: AppColors.lineStrong),
        labelStyle: AppText.label.copyWith(
          color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.onBrand : AppColors.ink),
        ),
        shape: _controlShape,
        showCheckmark: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.sunken,
        elevation: 0,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => AppText.small.copyWith(
            color: s.contains(WidgetState.selected) ? AppColors.ink : AppColors.inkMuted,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? AppColors.ink : AppColors.inkFaint),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shadowColor: const Color(0x66000000),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: const BorderSide(color: AppColors.line),
        ),
        labelTextStyle: const WidgetStatePropertyAll(AppText.body),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: Color(0x80000000),
        dragHandleColor: AppColors.lineStrong,
        showDragHandle: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(pageRadius))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        barrierColor: const Color(0x80000000),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
        titleTextStyle: AppText.title,
        contentTextStyle: AppText.body.copyWith(color: AppColors.inkMuted),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.brand, // background-inverted
        contentTextStyle: AppText.body.copyWith(color: AppColors.onBrand),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.brand),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.brand,
        foregroundColor: AppColors.onBrand,
        elevation: 3,
        highlightElevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
        extendedTextStyle: _buttonText,
      ),
    );
  }
}
