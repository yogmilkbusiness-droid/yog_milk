
import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Centralized Typography tokens for YOG MILK.
/// Unified Font Family across entire app: Philosopher (Regular & Bold)
class AppTypography {
  AppTypography._();

  static const String fontHeading = 'Philosopher';
  static const String fontBody = 'Philosopher';

  // Display Styles (Philosopher)
  static const TextStyle displayLarge = TextStyle(
    fontFamily: fontHeading,
    fontSize: 35,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    height: 1.25,
    color: AppColors.textPrimary,
  );

  static const TextStyle displayMedium = TextStyle(
    fontFamily: fontHeading,
    fontSize: 31,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
    height: 1.28,
    color: AppColors.textPrimary,
  );

  static const TextStyle displaySmall = TextStyle(
    fontFamily: fontHeading,
    fontSize: 27,
    fontWeight: FontWeight.w800,
    letterSpacing: 0,
    height: 1.33,
    color: AppColors.textPrimary,
  );

  // Headline Styles (Philosopher)
  static const TextStyle headlineLarge = TextStyle(
    fontFamily: fontHeading,
    fontSize: 25,
    fontWeight: FontWeight.w800,
    letterSpacing: 0,
    height: 1.36,
    color: AppColors.textPrimary,
  );

  static const TextStyle headlineMedium = TextStyle(
    fontFamily: fontHeading,
    fontSize: 22.5,
    fontWeight: FontWeight.w800,
    letterSpacing: 0,
    height: 1.4,
    color: AppColors.textPrimary,
  );

  static const TextStyle headlineSmall = TextStyle(
    fontFamily: fontHeading,
    fontSize: 20.5,
    fontWeight: FontWeight.w800,
    letterSpacing: 0,
    height: 1.4,
    color: AppColors.textPrimary,
  );

  // Title Styles (Afacad)
  static const TextStyle titleLarge = TextStyle(
    fontFamily: fontBody,
    fontSize: 19.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.15,
    height: 1.4,
    color: AppColors.textPrimary,
  );

  static const TextStyle titleMedium = TextStyle(
    fontFamily: fontBody,
    fontSize: 17.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.15,
    height: 1.42,
    color: AppColors.textPrimary,
  );

  static const TextStyle titleSmall = TextStyle(
    fontFamily: fontBody,
    fontSize: 16.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.1,
    height: 1.4,
    color: AppColors.textPrimary,
  );

  // Body Styles (Afacad)
  static const TextStyle bodyLarge = TextStyle(
    fontFamily: fontBody,
    fontSize: 18,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.25,
    height: 1.5,
    color: AppColors.textPrimary,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontFamily: fontBody,
    fontSize: 17,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.25,
    height: 1.45,
    color: AppColors.textSecondary,
  );

  static const TextStyle bodySmall = TextStyle(
    fontFamily: fontBody,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.4,
    height: 1.4,
    color: AppColors.textSecondary,
  );

  // Label / Button Styles (Afacad)
  static const TextStyle labelLarge = TextStyle(
    fontFamily: fontBody,
    fontSize: 17,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.1,
    height: 1.3,
    color: AppColors.textPrimary,
  );

  static const TextStyle labelMedium = TextStyle(
    fontFamily: fontBody,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.2,
    height: 1.3,
    color: AppColors.textSecondary,
  );

  static const TextStyle labelSmall = TextStyle(
    fontFamily: fontBody,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.3,
    height: 1.25,
    color: AppColors.textMuted,
  );

  // Numerical / Currency Emphasis (Afacad)
  static const TextStyle metricLarge = TextStyle(
    fontFamily: fontBody,
    fontSize: 30,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.5,
    height: 1.2,
    color: AppColors.textPrimary,
  );

  static const TextStyle metricMedium = TextStyle(
    fontFamily: fontBody,
    fontSize: 22.5,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
    height: 1.25,
    color: AppColors.textPrimary,
  );
}
