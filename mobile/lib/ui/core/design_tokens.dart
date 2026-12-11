import 'package:flutter/material.dart';

/// Canonical semantic design tokens strictly aligned with DESIGN.md
/// (EchoNote — Obsidian Island Minimalism).
abstract final class EchoColors {
  // Light stage
  static const background = Color(0xFFF1F2F4);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceSubtle = Color(0xFFF6F7F9);
  static const text = Color(0xFF141517);
  static const textMuted = Color(0xFF7A7E86);
  static const textSubtle = Color(0xFF9EA3AC);
  static const border = Color(0xFFE6E8EC);
  static const focus = Color(0xFF141517);

  // Obsidian Island capsules
  static const islandSurface = Color(0xFF000000);
  static const islandText = Color(0xFFFFFFFF);
  static const islandTextMuted = Color(0xFF9A9AA0);
  static const islandDivider = Color(0xFF262628);

  static const islandBtnNeutralBg = Color(0xFF2C2C2E);
  static const islandBtnNeutralFg = Color(0xFFFFFFFF);
  static const islandBtnStopBg = Color(0xFF3B1211);
  static const islandBtnStopFg = Color(0xFFFF3B30);
  static const islandBtnBookmarkBg = Color(0xFF422C12);
  static const islandBtnBookmarkFg = Color(0xFFFF9F0A);

  // Semantic status
  static const statusRecording = Color(0xFFFF3B30);
  static const statusBookmark = Color(0xFFFF9F0A);
  static const statusSynced = Color(0xFF34C759);
  static const statusError = Color(0xFFD92D20);
}

abstract final class EchoMetrics {
  static const double xs = 4;
  static const double small = 8;
  static const double medium = 16;
  static const double large = 24;
  static const double xl = 32;

  static const double screenGutter = 16;
  static const double cardPadding = 16;

  static const double radiusCard = 22;
  static const double radiusIsland = 32;
  static const double radiusPill = 9999;

  static const List<BoxShadow> islandShadow = [
    BoxShadow(
      color: Color(0x24000000),
      blurRadius: 28,
      offset: Offset(0, 10),
    ),
  ];
}

abstract final class EchoTextStyles {
  static const _tabularFeatures = [FontFeature.tabularFigures()];

  static const pageTitle = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: -0.5,
    color: EchoColors.text,
  );

  static const navTitle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: EchoColors.text,
  );

  static const cardTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.35,
    color: EchoColors.text,
  );

  static const body = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.65,
    color: EchoColors.text,
  );

  static const bodyMuted = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.65,
    color: EchoColors.textMuted,
  );

  static const caption = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    height: 1.4,
    color: EchoColors.textMuted,
  );

  static const tabularCaption = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.3,
    color: EchoColors.textMuted,
    fontFeatures: _tabularFeatures,
  );

  static const islandTimer = TextStyle(
    fontSize: 40,
    fontWeight: FontWeight.w500,
    height: 1.1,
    letterSpacing: -0.6,
    color: EchoColors.islandText,
    fontFeatures: _tabularFeatures,
  );

  static const islandTabularSmall = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    height: 1.2,
    color: EchoColors.islandTextMuted,
    fontFeatures: _tabularFeatures,
  );
}

ThemeData buildEchoTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: EchoColors.background,
    colorScheme: const ColorScheme.light(
      primary: EchoColors.text,
      onPrimary: EchoColors.surface,
      secondary: EchoColors.statusRecording,
      onSecondary: EchoColors.surface,
      surface: EchoColors.surface,
      onSurface: EchoColors.text,
      error: EchoColors.statusError,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: EchoColors.background,
      foregroundColor: EchoColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: EchoTextStyles.navTitle,
    ),
    dividerColor: EchoColors.border,
    splashFactory: InkSparkle.splashFactory,
  );
}
