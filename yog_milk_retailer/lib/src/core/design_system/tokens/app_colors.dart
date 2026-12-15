import 'package:flutter/material.dart';

/// Centralized color tokens for YOG MILK Retailer App.
/// Brand Identity: Teal & Turquoise (#128F83, #126E68, #E5F5F2, #B5DED7) & Soft Cream (#FFF5E8),
/// balanced with Pure White (#FFFFFF) and rare Very Light Blue (#EAF6FF).
class AppColors {
  AppColors._();

  // Primary Brand Identity - Primary Teal & Light Teal
  static const Color primary = Color(0xFF128F83);
  static const Color primaryContainer = Color(0xFFE5F5F2);
  static const Color primaryBorder = Color(0xFFB5DED7);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onPrimaryContainer = Color(0xFF126E68);

  // Secondary Brand Accent - Dark Teal (for text, links, icons on light surfaces)
  static const Color secondary = Color(0xFF126E68);
  static const Color secondaryContainer = Color(0xFFE5F5F2);
  static const Color secondaryLight = Color(0xFFB5DED7);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color onSecondaryContainer = Color(0xFF126E68);

  // Pure White Page Background & Selective Cream Highlights
  static const Color background = Color(0xFFFFFFFF); // Pure White Page Background
  static const Color surfaceVedic = Color(0xFFFFF5E8); // Selective Soft Cream
  static const Color surface = Color(0xFFFFFFFF); // Pure White Card Surface
  static const Color surfaceContainerLow = Color(0xFFFFFBF7); // Soft Ivory Tint
  static const Color surfaceContainerHigh = Color(0xFFFFF5E8); // Soft Cream Highlight
  static const Color surfaceContainerHighest = Color(0xFFE5F5F2);

  // Rare Supporting Accent - Very Light Blue (use sparingly for cold-chain / info)
  static const Color infoLightBlue = Color(0xFFEAF6FF);
  static const Color infoLightBlueBorder = Color(0xFFCBE4F7);
  static const Color onInfoLightBlue = Color(0xFF2C4A63);

  // Warm Supporting Neutrals (Typography, Borders, Dividers, Disabled)
  static const Color textPrimary = Color(0xFF2B2118); // Deep Warm Charcoal
  static const Color textSecondary = Color(0xFF66584C); // Muted Warm Grey-Brown
  static const Color textMuted = Color(0xFF8F8073); // Warm Taupe-Grey
  static const Color textDisabled = Color(0xFFA6998C);
  static const Color surfaceDisabled = Color(0xFFF3ECE4);
  static const Color onSurface = Color(0xFF2B2118);

  // Borders & Dividers
  static const Color borderSubtle = Color(0xFFEDE0D1);
  static const Color borderOutline = Color(0xFFD8C7B4);
  static const Color divider = Color(0xFFEFE3D5);

  // Semantic Status Colors (Harmonized with Warm Orange & Cream)
  // Success (Delivered, Paid, Operational Open)
  static const Color statusSuccess = Color(0xFF2E7D32);
  static const Color statusSuccessContainer = Color(0xFFEAF7EE);
  static const Color statusSuccessBorder = Color(0xFFB7E4C7);
  static const Color onStatusSuccess = Color(0xFF165B33);

  // Warning / Pending (Pending Payment, Placed, Processing)
  static const Color statusWarning = Color(0xFFC26D1F);
  static const Color statusWarningContainer = Color(0xFFFFF1DC);
  static const Color statusWarningBorder = Color(0xFFF5C98E);
  static const Color onStatusWarning = Color(0xFF6E3808);

  // Error / Blocked / Cancelled (Ordering Closed, Debt Block, Failed)
  static const Color statusError = Color(0xFFC53030);
  static const Color statusErrorContainer = Color(0xFFFDECEC);
  static const Color statusErrorBorder = Color(0xFFF8B4B4);
  static const Color onStatusError = Color(0xFF7F1D1D);

  // Info / Transit (Out for delivery, Assigned - Rare Light Blue)
  static const Color statusInfo = Color(0xFF3B7CA8);
  static const Color statusInfoContainer = Color(0xFFEAF6FF);
  static const Color statusInfoBorder = Color(0xFFCBE4F7);
  static const Color onStatusInfo = Color(0xFF2C4A63);

  // Neutral / Draft
  static const Color statusNeutral = Color(0xFF66584C);
  static const Color statusNeutralContainer = Color(0xFFF4EDE5);
  static const Color statusNeutralBorder = Color(0xFFE2D6C8);
  static const Color onStatusNeutral = Color(0xFF2B2118);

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
