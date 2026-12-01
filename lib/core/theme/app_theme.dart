import 'package:flutter/material.dart';

/// Brand palette of the app ("Elegant Green" finance theme).
/// Every page takes its colors from here or from the theme built below.
class AppColors {
  AppColors._();

  /// Deep emerald: app bars, primary buttons, brand.
  static const brand = Color(0xFF0B6E4F);
  static const brandDark = Color(0xFF064E38);
  static const brandLight = Color(0xFF14A06F);

  /// Soft tint of the brand for chips, selected items and icon circles.
  static const brandTint = Color(0xFFE3F3EC);

  /// Credit / positive balance / رسید.
  static const credit = Color(0xFF15803D);
  static const creditTint = Color(0xFFE6F4EA);

  /// Debt / negative balance / برد.
  static const debt = Color(0xFFD32F2F);
  static const debtTint = Color(0xFFFDECEC);

  /// Page background, cards and lines.
  static const background = Color(0xFFF3F6F5);
  static const surface = Colors.white;
  static const outline = Color(0xFFE2E8E5);

  /// Text.
  static const textPrimary = Color(0xFF15211C);
  static const textSecondary = Color(0xFF5E6E67);
  static const textMuted = Color(0xFF8C9A94);

  /// Gradient for the hero cards (dashboard, card reader, lock screen).
  static const heroGradient = LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: [brandDark, brand, brandLight],
    stops: [0, 0.55, 1],
  );
}

/// Spacing scale (multiples of 4) used for all paddings and gaps.
class AppSpace {
  AppSpace._();
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 28.0;

  /// Horizontal padding of every page.
  static const page = 16.0;
}

/// Corner radii.
class AppRadius {
  AppRadius._();
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 20.0;
  static const xl = 26.0;
}

class AppTheme {
  AppTheme._();

  static const _font = 'Vazirmatn';

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.brand,
      onPrimary: Colors.white,
      primaryContainer: AppColors.brandTint,
      onPrimaryContainer: AppColors.brandDark,
      secondary: AppColors.brandLight,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF8FAF9),
      surfaceContainer: const Color(0xFFF1F5F3),
      surfaceContainerHigh: const Color(0xFFEBF0EE),
      surfaceContainerHighest: const Color(0xFFE5ECE9),
      error: AppColors.debt,
      onError: Colors.white,
      outline: const Color(0xFFC5D0CB),
      outlineVariant: AppColors.outline,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: _font,
      scaffoldBackgroundColor: AppColors.background,
    );

    final text = base.textTheme.apply(
      fontFamily: _font,
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    );
    final textTheme = text.copyWith(
      headlineSmall: text.headlineSmall
          ?.copyWith(fontWeight: FontWeight.w700, height: 1.3),
      titleLarge:
          text.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 20),
      titleMedium:
          text.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 16),
      titleSmall: text.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
        fontSize: 14,
        color: AppColors.textSecondary,
      ),
      bodyLarge: text.bodyLarge?.copyWith(fontSize: 15, height: 1.5),
      bodyMedium: text.bodyMedium?.copyWith(fontSize: 14, height: 1.5),
      bodySmall: text.bodySmall?.copyWith(
        fontSize: 12.5,
        height: 1.5,
        color: AppColors.textSecondary,
      ),
      labelLarge:
          text.labelLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
    );

    const fieldRadius = BorderRadius.all(Radius.circular(AppRadius.md));
    const buttonShape = RoundedRectangleBorder(borderRadius: fieldRadius);
    const buttonText = TextStyle(
      fontFamily: _font,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary,
        titleTextStyle: textTheme.titleLarge?.copyWith(fontSize: 19),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.outline),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.outline,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF6F8F7),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        labelStyle: const TextStyle(color: AppColors.textSecondary),
        floatingLabelStyle: const TextStyle(
          color: AppColors.brand,
          fontWeight: FontWeight.w700,
        ),
        hintStyle: const TextStyle(color: AppColors.textMuted),
        helperStyle: const TextStyle(color: AppColors.textMuted),
        prefixIconColor: AppColors.textSecondary,
        suffixStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w700,
        ),
        border: const OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: AppColors.outline),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: AppColors.outline),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: AppColors.brand, width: 1.6),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: AppColors.debt),
        ),
        focusedErrorBorder: const OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: AppColors.debt, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: buttonShape,
          textStyle: buttonText,
          elevation: 0,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: buttonShape,
          textStyle: buttonText,
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.brand,
          elevation: 0,
          side: const BorderSide(color: AppColors.outline),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: buttonShape,
          textStyle: buttonText.copyWith(fontSize: 15),
          foregroundColor: AppColors.brand,
          side: const BorderSide(color: AppColors.outline, width: 1.2),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.brand,
          textStyle: buttonText.copyWith(fontSize: 14.5),
          shape: buttonShape,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: AppColors.textSecondary),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.brand,
        foregroundColor: Colors.white,
        elevation: 3,
        highlightElevation: 4,
        extendedTextStyle: buttonText,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48)),
          textStyle: WidgetStatePropertyAll(buttonText.copyWith(fontSize: 15)),
          shape: const WidgetStatePropertyAll(buttonShape),
          side: const WidgetStatePropertyAll(
            BorderSide(color: AppColors.outline),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? AppColors.brandTint
                : AppColors.surface,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.brandTint,
        side: const BorderSide(color: AppColors.outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        labelStyle: const TextStyle(
          fontFamily: _font,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        iconColor: AppColors.textSecondary,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        elevation: 0,
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.brandTint,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? AppColors.brand
                : AppColors.textMuted,
            size: 24,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontFamily: _font,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: s.contains(WidgetState.selected)
                ? AppColors.brand
                : AppColors.textMuted,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        titleTextStyle: textTheme.titleLarge?.copyWith(fontSize: 18),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.textPrimary,
        contentTextStyle: const TextStyle(
          fontFamily: _font,
          color: Colors.white,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: const TextStyle(
          fontFamily: _font,
          fontSize: 14.5,
          color: AppColors.textPrimary,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.brand,
        linearTrackColor: AppColors.brandTint,
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: const WidgetStatePropertyAll(AppColors.brandTint),
        headingTextStyle: const TextStyle(
          fontFamily: _font,
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: AppColors.brandDark,
        ),
        dataTextStyle: const TextStyle(
          fontFamily: _font,
          fontSize: 13.5,
          color: AppColors.textPrimary,
        ),
        dividerThickness: 0.8,
      ),
    );
  }
}
