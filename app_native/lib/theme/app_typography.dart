import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// App-wide typography tokens matching the Stitch design system:
/// - **Be Vietnam Pro** for Vietnamese headlines, titles, labels, and body copy.
/// - **Inter** (with tabular numerals) for KPI metrics, order codes, dates, and phone numbers.
class AppTypography {
  const AppTypography._();

  static const String primaryFontName = 'Be Vietnam Pro';
  static const String metricFontName = 'Inter';

  static const List<String> _primaryFallback = [
    primaryFontName,
    metricFontName,
    'Roboto',
    'sans-serif',
  ];

  static const List<String> _metricFallback = [
    metricFontName,
    primaryFontName,
    'Roboto',
    'sans-serif',
  ];

  static bool get _shouldUseGoogleFonts {
    if (!GoogleFonts.config.allowRuntimeFetching) return false;
    try {
      final binding = WidgetsBinding.instance;
      // Avoid blocked HTTP font fetches inside flutter_test environments.
      if (binding.runtimeType.toString().contains('Test')) {
        return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Resolved font family string for [ThemeData.fontFamily].
  static String get primaryFontFamily {
    if (!_shouldUseGoogleFonts) return primaryFontName;
    try {
      return GoogleFonts.beVietnamPro().fontFamily ?? primaryFontName;
    } catch (_) {
      return primaryFontName;
    }
  }

  /// Resolved font family string for numeric/metric text styles.
  static String get metricFontFamily {
    if (!_shouldUseGoogleFonts) return metricFontName;
    try {
      return GoogleFonts.inter().fontFamily ?? metricFontName;
    } catch (_) {
      return metricFontName;
    }
  }

  /// Applies **Be Vietnam Pro** across a [TextTheme] with safe fallback.
  static TextTheme applyPrimaryTextTheme(TextTheme base) {
    if (!_shouldUseGoogleFonts) {
      return base.apply(
        fontFamily: primaryFontName,
        fontFamilyFallback: _primaryFallback,
      );
    }
    try {
      return GoogleFonts.beVietnamProTextTheme(base);
    } catch (_) {
      return base.apply(
        fontFamily: primaryFontName,
        fontFamilyFallback: _primaryFallback,
      );
    }
  }

  /// Builds a **Be Vietnam Pro** [TextStyle] with safe fallback.
  static TextStyle primary({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
    double? letterSpacing,
    TextLeadingDistribution? leadingDistribution,
  }) {
    final base = TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      leadingDistribution:
          leadingDistribution ??
          (height != null ? TextLeadingDistribution.even : null),
      fontFamilyFallback: _primaryFallback,
    );
    if (!_shouldUseGoogleFonts) {
      return base.copyWith(fontFamily: primaryFontName);
    }
    try {
      return GoogleFonts.beVietnamPro(textStyle: base);
    } catch (_) {
      return base.copyWith(fontFamily: primaryFontName);
    }
  }

  /// Builds an **Inter** [TextStyle] with tabular figures for metrics, order codes,
  /// timestamps, phone numbers, and counters.
  static TextStyle metric({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
    double? letterSpacing,
    TextStyle? textStyle,
  }) {
    final base = (textStyle ?? const TextStyle()).copyWith(
      fontSize: fontSize ?? textStyle?.fontSize,
      fontWeight: fontWeight ?? textStyle?.fontWeight,
      color: color ?? textStyle?.color,
      height: height ?? textStyle?.height,
      letterSpacing: letterSpacing ?? textStyle?.letterSpacing,
      fontFeatures: const [FontFeature.tabularFigures()],
      fontFamilyFallback: _metricFallback,
    );
    if (!_shouldUseGoogleFonts) {
      return base.copyWith(fontFamily: metricFontName);
    }
    try {
      return GoogleFonts.inter(textStyle: base);
    } catch (_) {
      return base.copyWith(fontFamily: metricFontName);
    }
  }
}
