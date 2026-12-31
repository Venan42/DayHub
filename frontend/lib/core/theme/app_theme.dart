import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

class AppTheme {
  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.accentRed,
      brightness: Brightness.dark,
    ).copyWith(
      primary: AppColors.accentRed,
      onPrimary: AppColors.black,
      primaryContainer: AppColors.accentRed,
      onPrimaryContainer: AppColors.black,
      secondary: AppColors.accentRedMuted,
      secondaryContainer: AppColors.accentRed,
      onSecondaryContainer: AppColors.black,
      surface: AppColors.blackSurface,
      onSurface: AppColors.lightText,
      surfaceContainerLowest: AppColors.blackSurface,
      surfaceContainerLow: AppColors.blackSurface,
      surfaceContainer: AppColors.blackSurface,
      surfaceContainerHigh: AppColors.blackElevated,
      surfaceContainerHighest: AppColors.blackElevated,
      surfaceTint: Colors.transparent,
      error: AppColors.errorRed,
      onError: AppColors.white,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final textTheme = base.textTheme.apply(
      bodyColor: AppColors.lightText,
      displayColor: AppColors.lightText,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.black,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.black,
        foregroundColor: AppColors.accentRedMuted,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: AppColors.accentRedMuted,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.5,
          fontSize: 18,
        ),
      ),
      textTheme: textTheme.copyWith(
        titleLarge: textTheme.titleLarge?.copyWith(
          color: AppColors.lightText,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
        bodyMedium: textTheme.bodyMedium?.copyWith(color: AppColors.lightText),
        bodyLarge: textTheme.bodyLarge?.copyWith(color: AppColors.lightText),
        labelMedium: textTheme.labelMedium?.copyWith(
          color: AppColors.accentRedMuted,
          letterSpacing: 1,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.blackSurface,
        labelStyle: const TextStyle(color: AppColors.accentRedMuted),
        floatingLabelStyle: const TextStyle(color: AppColors.accentRedMuted),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.accentRedMuted),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.accentRedMuted),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.accentRedMuted, width: 2),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.errorRed, width: 1.5),
        ),
        focusedErrorBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.errorRed, width: 2),
        ),
        errorStyle: const TextStyle(color: AppColors.errorRed),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accentRed,
          foregroundColor: AppColors.black,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          elevation: 0,
          textStyle: base.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.accentRedMuted),
      ),
      iconTheme: const IconThemeData(color: AppColors.accentRedMuted),
      dividerColor: AppColors.blackElevated,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.blackElevated,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.lightText,
        ),
        actionTextColor: AppColors.accentRedMuted,
      ),
    );
  }

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.accentRedLight,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.accentRedLight,
      onPrimary: AppColors.white,
      primaryContainer: AppColors.accentRedLight,
      onPrimaryContainer: AppColors.white,
      secondary: AppColors.darkText,
      secondaryContainer: AppColors.accentRedLight,
      onSecondaryContainer: AppColors.white,
      surface: AppColors.white,
      onSurface: AppColors.darkText,
      surfaceContainerLowest: AppColors.white,
      surfaceContainerLow: const Color(0xFFF1F1EE),
      surfaceContainer: const Color(0xFFF1F1EE),
      surfaceContainerHigh: const Color(0xFFE9E9E5),
      surfaceContainerHighest: const Color(0xFFE9E9E5),
      surfaceTint: Colors.transparent,
      error: AppColors.errorRed,
      onError: AppColors.white,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final textTheme = base.textTheme.apply(
      bodyColor: AppColors.darkText,
      displayColor: AppColors.darkText,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.white,
      textTheme: textTheme.copyWith(
        titleLarge: textTheme.titleLarge?.copyWith(
          color: AppColors.darkText,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
        bodyMedium: textTheme.bodyMedium?.copyWith(color: AppColors.darkText),
        bodyLarge: textTheme.bodyLarge?.copyWith(color: AppColors.darkText),
        labelMedium: textTheme.labelMedium?.copyWith(
          color: AppColors.darkText,
          letterSpacing: 0.8,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.darkText,
        elevation: 0,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: AppColors.darkText,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Color(0xFFF1F1EE),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.darkText),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.accentRedLight, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.errorRed, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accentRedLight,
          foregroundColor: AppColors.white,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.accentRedLight),
      ),
      snackBarTheme: SnackBarThemeData(
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.darkText,
        ),
      ),
    );
  }
}