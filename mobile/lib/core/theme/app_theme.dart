import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Material theme built from the Stitch tokens: Manrope headings, Inter body,
/// 8px controls, 10px cards, 12px sheets, hairline borders instead of shadows.
class AppTheme {
  const AppTheme._();

  static const radius = 8.0;
  static const cardRadius = 10.0;
  static const sheetRadius = 12.0;

  static const _heading = 'Manrope';
  static const _body = 'Inter';

  static TextStyle _h(double size, double height, double tracking) => TextStyle(
        fontFamily: _heading,
        fontSize: size,
        height: height / size,
        letterSpacing: tracking,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      );

  static TextStyle _b(double size, double height,
          {FontWeight weight = FontWeight.w400,
          double tracking = 0,
          Color color = AppColors.ink}) =>
      TextStyle(
        fontFamily: _body,
        fontSize: size,
        height: height / size,
        letterSpacing: tracking,
        fontWeight: weight,
        color: color,
      );

  static final textTheme = TextTheme(
    displaySmall: _h(28, 34, -0.4), // display-lg-mobile
    headlineLarge: _h(28, 34, -0.4),
    headlineMedium: _h(24, 30, -0.3), // headline-lg
    headlineSmall: _h(20, 26, -0.2), // headline-md
    titleLarge: _h(20, 26, -0.2),
    titleMedium: _h(16, 22, -0.1), // title-md
    titleSmall: _b(14, 20, weight: FontWeight.w600),
    bodyLarge: _b(15, 22), // body-lg
    bodyMedium: _b(14, 20, color: AppColors.inkMuted), // body-md
    bodySmall: _b(13, 18, color: AppColors.inkMuted), // body-sm
    labelLarge: _b(14, 20, weight: FontWeight.w600, tracking: 0.1),
    labelMedium: _b(12, 16,
        weight: FontWeight.w500, tracking: 0.2, color: AppColors.inkMuted),
    labelSmall: _b(12, 16,
        weight: FontWeight.w500, tracking: 0.3, color: AppColors.inkMuted),
  );

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.accent,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.accent,
      onPrimary: Colors.white,
      primaryContainer: AppColors.accentSoft,
      onPrimaryContainer: AppColors.accentDeep,
      secondary: AppColors.inkMuted,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.inkMuted,
      surfaceContainerLowest: AppColors.surface,
      surfaceContainerLow: AppColors.surfaceMuted,
      surfaceContainer: AppColors.surfaceMuted,
      surfaceContainerHigh: AppColors.surface,
      surfaceContainerHighest: AppColors.surfaceHigh,
      outline: AppColors.outline,
      outlineVariant: AppColors.border,
      error: AppColors.danger,
      surfaceTint: Colors.transparent,
    );

    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: color, width: width),
        );
    const buttonText =
        TextStyle(fontFamily: _body, fontSize: 14, fontWeight: FontWeight.w600);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: _body,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleMedium,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      dividerTheme: const DividerThemeData(
          color: AppColors.border, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        hintStyle: textTheme.bodyMedium?.copyWith(color: AppColors.inkFaint),
        labelStyle: textTheme.bodyMedium,
        prefixIconColor: AppColors.inkMuted,
        suffixIconColor: AppColors.inkMuted,
        border: border(AppColors.border),
        enabledBorder: border(AppColors.border),
        focusedBorder: border(AppColors.accent, 1.5),
        errorBorder: border(AppColors.danger),
        focusedErrorBorder: border(AppColors.danger, 1.5),
        errorStyle: const TextStyle(color: AppColors.danger, fontSize: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.surfaceHigh,
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          side: const BorderSide(color: AppColors.border),
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accent,
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: AppColors.inkMuted),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.accentSoft,
        side: WidgetStateBorderSide.resolveWith((states) => BorderSide(
            color: states.contains(WidgetState.selected)
                ? AppColors.accent
                : AppColors.border)),
        // Chips resolve only the label *color* per state (not a whole WidgetStateTextStyle).
        labelStyle: TextStyle(
          fontFamily: _body,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: WidgetStateColor.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? AppColors.accent
                  : AppColors.ink),
        ),
        showCheckmark: false,
        shape: shape,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          selectedBackgroundColor: AppColors.accentSoft,
          selectedForegroundColor: AppColors.accent,
          side: const BorderSide(color: AppColors.border),
          shape: shape,
          textStyle: const TextStyle(
              fontFamily: _body, fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: AppColors.border,
        shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(sheetRadius))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: const BorderSide(color: AppColors.border),
        ),
        titleTextStyle: textTheme.titleMedium,
        contentTextStyle: textTheme.bodyMedium,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: AppColors.inkMuted,
        contentPadding: EdgeInsets.zero,
        titleTextStyle: textTheme.bodyLarge,
        subtitleTextStyle: textTheme.bodySmall,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.accent,
        linearTrackColor: AppColors.surfaceHigh,
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: AppColors.accent,
        inactiveTrackColor: AppColors.cobaltSoft,
        thumbColor: AppColors.accent,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        shape: shape,
        contentTextStyle: const TextStyle(
            fontFamily: _body, fontSize: 14, color: Colors.white),
      ),
    );
  }
}
