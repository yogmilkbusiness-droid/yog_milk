import 'package:flutter/material.dart';

/// Centralized color tokens for YOG MILK Retailer App.
/// Official YogMilk Visual Design System Palette:
/// - Primary Navy Blue (#173B78), Secondary Navy Blue (#244A86)
/// - Pure White (#FFFFFF), Soft Lavender (#EEF2FF), Light Lavender (#E4EAFE)
/// - Primary Orange (#F28C28), Soft Orange (#FFF0DF)
/// - Primary Cream (#FFF7E8), Warm Cream (#F8EBD5)
/// - Primary Text (#243247), Secondary Text (#64748B), Border (#DCE4F8)
class AppColors {
  AppColors._();

  // Primary Brand Identity - Navy Blue & Soft/Light Lavender
  static const Color primary = Color(0xFF173B78);
  static const Color deepNavy = Color(0xFF173B78);
  static const Color softLavender = Color(0xFFEEF2FF);
  static const Color lightBlueBackground = Color(0xFFEEF2FF);
  static const Color primaryContainer = Color(0xFFE4EAFE);
  static const Color primaryBorder = Color(0xFFDCE4F8);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onPrimaryContainer = Color(0xFF173B78);

  // Secondary Navy & Orange Accents
  static const Color secondary = Color(0xFF244A86);
  static const Color secondaryContainer = Color(0xFFE4EAFE);
  static const Color secondaryLight = Color(0xFFF28C28);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color onSecondaryContainer = Color(0xFF173B78);

  // Official Orange & Cream Palette Tokens
  static const Color brandOrange = Color(0xFFF28C28);
  static const Color accentGold = Color(0xFFF28C28);
  static const Color amberGold = Color(0xFFF28C28);
  static const Color amberGoldContainer = Color(0xFFFFF0DF);
  static const Color surfaceCream = Color(0xFFFFF7E8);
  static const Color warmCream = Color(0xFFF8EBD5);
  static const Color slateNavy = Color(0xFF64748B);
  static const Color paleNavyTint = Color(0xFFE4EAFE);

  // Soft Lavender (#EEF2FF) Background & Pure White (#FFFFFF) Surfaces
  static const Color background = Color(0xFFEEF2FF);
  static const Color surfaceVedic = Color(0xFFFFF7E8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceContainerLow = Color(0xFFEEF2FF);
  static const Color surfaceContainerHigh = Color(0xFFE4EAFE);
  static const Color surfaceContainerHighest = Color(0xFFDCE4F8);

  // Supporting Tint - Light Lavender
  static const Color infoLightBlue = Color(0xFFE4EAFE);
  static const Color infoLightBlueBorder = Color(0xFFDCE4F8);
  static const Color onInfoLightBlue = Color(0xFF173B78);

  // Neutrals (Typography, Borders, Dividers, Disabled)
  static const Color textPrimary = Color(0xFF243247);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textDisabled = Color(0xFF94A3B8);
  static const Color surfaceDisabled = Color(0xFFE4EAFE);
  static const Color onSurface = Color(0xFF243247);

  // Borders & Dividers
  static const Color borderSubtle = Color(0xFFDCE4F8);
  static const Color borderOutline = Color(0xFFDCE4F8);
  static const Color divider = Color(0xFFDCE4F8);

  // Semantic Status Colors
  // Success (Delivered, Paid, Operational Open)
  static const Color statusSuccess = Color(0xFF1F7A4C);
  static const Color statusSuccessContainer = Color(0xFFEAF7F0);
  static const Color statusSuccessBorder = Color(0xFFBCE3CD);
  static const Color onStatusSuccess = Color(0xFF145333);

  // Warning / Pending (Pending Payment, Placed, Processing)
  static const Color statusWarning = Color(0xFFD98218);
  static const Color statusWarningContainer = Color(0xFFFAF0E1);
  static const Color statusWarningBorder = Color(0xFFF2D4A7);
  static const Color onStatusWarning = Color(0xFF8A4F0B);

  // Error / Blocked / Cancelled (Soft Red / Pink Warning)
  static const Color statusError = Color(0xFFDC3545);
  static const Color statusErrorContainer = Color(0xFFFFF1F2);
  static const Color statusErrorBorder = Color(0xFFFAD1D6);
  static const Color onStatusError = Color(0xFF9F1239);

  // Info / Transit (Out for delivery, Assigned)
  static const Color statusInfo = Color(0xFF142F68);
  static const Color statusInfoContainer = Color(0xFFEAF0FF);
  static const Color statusInfoBorder = Color(0xFFD5E0F5);
  static const Color onStatusInfo = Color(0xFF142F68);

  // Neutral / Draft
  static const Color statusNeutral = Color(0xFF68758F);
  static const Color statusNeutralContainer = Color(0xFFF5F8FF);
  static const Color statusNeutralBorder = Color(0xFFE7ECF5);
  static const Color onStatusNeutral = Color(0xFF142F68);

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
