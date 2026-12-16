import 'package:flutter/material.dart';

/// Centralized color tokens for YOG MILK Retailer App.
/// Modern App Re-Brand Palette:
/// - Primary Brand Navy (#14244D), Primary Text (#0D1B3E), Slate Navy (#3A5075)
/// - Surface Cream (#FAF8F2), Base White (#FFFFFF), Pale Navy Tint (#EEF2F6)
/// - Accent Gold (#E89C1E), Amber Gold (#F59E0B)
class AppColors {
  AppColors._();

  // Primary Brand Identity - Primary Brand Navy & Pale Navy Tint
  static const Color primary = Color(0xFF14244D);
  static const Color primaryContainer = Color(0xFFEEF2F6);
  static const Color primaryBorder = Color(0xFFD0D8E4);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onPrimaryContainer = Color(0xFF0D1B3E);

  // Secondary Brand & Gold Accents
  static const Color secondary = Color(0xFF14244D);
  static const Color secondaryContainer = Color(0xFFEEF2F6);
  static const Color secondaryLight = Color(0xFFE89C1E);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color onSecondaryContainer = Color(0xFF0D1B3E);

  // Explicit Reference Palette Tokens
  static const Color brandOrange = Color(0xFFFF7F26);
  static const Color accentGold = Color(0xFFE89C1E);
  static const Color amberGold = Color(0xFFF59E0B);
  static const Color amberGoldContainer = Color(0xFFFEF3C7);
  static const Color surfaceCream = Color(0xFFFAF8F2);
  static const Color slateNavy = Color(0xFF3A5075);
  static const Color paleNavyTint = Color(0xFFEEF2F6);

  // White (#FFFFFF) Screen Background & Base White Card Containers
  static const Color background = Color(0xFFFFFFFF); // Screen Background (#FFFFFF)
  static const Color surfaceVedic = Color(0xFFFAF8F2); // Surface Cream
  static const Color surface = Color(0xFFFFFFFF); // Base White Card Container
  static const Color surfaceContainerLow = Color(0xFFFAF8F2); // Surface Cream
  static const Color surfaceContainerHigh = Color(0xFFEEF2F6); // Pale Navy Tint
  static const Color surfaceContainerHighest = Color(0xFFE2E8F0);

  // Supporting Tint - Pale Navy Tint (status bars, badges, subtle shading)
  static const Color infoLightBlue = Color(0xFFEEF2F6);
  static const Color infoLightBlueBorder = Color(0xFFD0D8E4);
  static const Color onInfoLightBlue = Color(0xFF0D1B3E);

  // Navy Neutrals (Typography, Borders, Dividers, Disabled)
  static const Color textPrimary = Color(0xFF0D1B3E); // Primary Text
  static const Color textSecondary = Color(0xFF3A5075); // Slate Navy
  static const Color textMuted = Color(0xFF3A5075); // Slate Navy
  static const Color textDisabled = Color(0xFF8C9BB2);
  static const Color surfaceDisabled = Color(0xFFEEF2F6);
  static const Color onSurface = Color(0xFF0D1B3E);

  // Borders & Dividers
  static const Color borderSubtle = Color(0xFFE2E8F0);
  static const Color borderOutline = Color(0xFFCBD5E1);
  static const Color divider = Color(0xFFEEF2F6);

  // Semantic Status Colors (Harmonized with Navy, Cream & Gold)
  // Success (Delivered, Paid, Operational Open)
  static const Color statusSuccess = Color(0xFF2E7D32);
  static const Color statusSuccessContainer = Color(0xFFEAF7EE);
  static const Color statusSuccessBorder = Color(0xFFB7E4C7);
  static const Color onStatusSuccess = Color(0xFF165B33);

  // Warning / Pending (Pending Payment, Placed, Processing)
  static const Color statusWarning = Color(0xFFE89C1E);
  static const Color statusWarningContainer = Color(0xFFFEF6E6);
  static const Color statusWarningBorder = Color(0xFFF59E0B);
  static const Color onStatusWarning = Color(0xFF7C4A03);

  // Error / Blocked / Cancelled (Ordering Closed, Debt Block, Failed)
  static const Color statusError = Color(0xFFC53030);
  static const Color statusErrorContainer = Color(0xFFFDECEC);
  static const Color statusErrorBorder = Color(0xFFF8B4B4);
  static const Color onStatusError = Color(0xFF7F1D1D);

  // Info / Transit (Out for delivery, Assigned)
  static const Color statusInfo = Color(0xFF14244D);
  static const Color statusInfoContainer = Color(0xFFEEF2F6);
  static const Color statusInfoBorder = Color(0xFFD0D8E4);
  static const Color onStatusInfo = Color(0xFF0D1B3E);

  // Neutral / Draft
  static const Color statusNeutral = Color(0xFF3A5075);
  static const Color statusNeutralContainer = Color(0xFFEEF2F6);
  static const Color statusNeutralBorder = Color(0xFFD0D8E4);
  static const Color onStatusNeutral = Color(0xFF0D1B3E);

  // Compatibility aliases preserved for existing token references
  static const Color primaryNavy = textPrimary;
  static const Color primaryContainerNavy = primary;
  static const Color secondaryContainerAmber = primary;
  static const Color backgroundMilk = background;
  static const Color outline = textMuted;
  static const Color outlineVariant = borderOutline;
  static const Color onSurfaceVariant = textSecondary;
  static const Color error = statusError;
  static const Color errorContainer = statusErrorContainer;
}
