import 'package:flutter/material.dart';

/// Centralized elevation and shadow tokens for the YogMilk theme.
/// Soft, cool navy-tinted diffused shadows that keep surfaces light and airy.
class AppShadows {
  AppShadows._();

  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x0A142F68),
      blurRadius: 16,
      offset: Offset(0, 4),
      spreadRadius: 0,
    ),
    BoxShadow(
      color: Color(0x05142F68),
      blurRadius: 4,
      offset: Offset(0, 1),
      spreadRadius: 0,
    ),
  ];

  static const List<BoxShadow> elevated = [
    BoxShadow(
      color: Color(0x14142F68),
      blurRadius: 20,
      offset: Offset(0, 6),
      spreadRadius: 0,
    ),
    BoxShadow(
      color: Color(0x08142F68),
      blurRadius: 6,
      offset: Offset(0, 2),
      spreadRadius: 0,
    ),
  ];

  static const List<BoxShadow> bottomBar = [
    BoxShadow(
      color: Color(0x0F142F68),
      blurRadius: 18,
      offset: Offset(0, -4),
      spreadRadius: 0,
    ),
  ];
}
