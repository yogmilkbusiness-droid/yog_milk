import 'package:flutter/material.dart';

/// Centralized elevation and shadow tokens for the YogMilk theme.
/// Soft, warm diffused shadows that keep surfaces light and clean.
class AppShadows {
  AppShadows._();

  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x082B2118),
      blurRadius: 10,
      offset: Offset(0, 2),
      spreadRadius: 0,
    ),
    BoxShadow(
      color: Color(0x042B2118),
      blurRadius: 4,
      offset: Offset(0, 1),
      spreadRadius: 0,
    ),
  ];

  static const List<BoxShadow> elevated = [
    BoxShadow(
      color: Color(0x102B2118),
      blurRadius: 14,
      offset: Offset(0, 4),
      spreadRadius: 0,
    ),
    BoxShadow(
      color: Color(0x082B2118),
      blurRadius: 6,
      offset: Offset(0, 2),
      spreadRadius: 0,
    ),
  ];

  static const List<BoxShadow> bottomBar = [
    BoxShadow(
      color: Color(0x0A2B2118),
      blurRadius: 12,
      offset: Offset(0, -3),
      spreadRadius: 0,
    ),
  ];
}
