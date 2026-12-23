import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// Non-ColorScheme design tokens: spacing, radii, store palette, success.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.spacing4,
    required this.spacing8,
    required this.spacing12,
    required this.spacing16,
    required this.spacing24,
    required this.spacing32,
    required this.spacing48,
    required this.radiusSm,
    required this.radiusMd,
    required this.radiusLg,
    required this.radiusXl,
    required this.radiusCheckbox,
    required this.radiusPill,
    required this.addItemRadius,
    required this.addItemPadding,
    required this.addItemDockPadding,
    required this.addItemDockPaddingBottom,
    required this.addItemNameMinHeight,
    required this.addItemDetailsMinHeight,
    required this.addItemButtonSize,
    required this.addItemGap,
    required this.addItemFocusRadius,
    required this.addItemDivider,
    required this.homeBoardGap,
    required this.homeBoardRightOffset,
    required this.homeCardMinHeight,
    required this.homeCardTallMinHeight,
    required this.homeCardTiltDegrees,
    required this.homeCardColorMix,
    required this.homeCardBlobSize,
    required this.homeCardProgressHeight,
    required this.homeInboxPillMaxWidth,
    required this.homeTextScaleSingleColumn,
    required this.storePalette,
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
  });

  /// Spacing scale from design system 3.3 (base unit 4).
  final double spacing4;
  final double spacing8;
  final double spacing12;
  final double spacing16;
  final double spacing24;
  final double spacing32;
  final double spacing48;

  /// Corner radii from design system 3.4.
  final double radiusSm;
  final double radiusMd;
  final double radiusLg;
  final double radiusXl;
  final double radiusCheckbox;
  final double radiusPill;

  /// Add-item composer (APP-UX01). Row heights are minimums and may grow.
  final double addItemRadius;
  final double addItemPadding;
  final double addItemDockPadding;
  final double addItemDockPaddingBottom;
  final double addItemNameMinHeight;
  final double addItemDetailsMinHeight;
  final double addItemButtonSize;
  final double addItemGap;
  final double addItemFocusRadius;
  final double addItemDivider;

  /// Home board layout from design system 3.12 (minimum heights may grow).
  final double homeBoardGap;
  final double homeBoardRightOffset;
  final double homeCardMinHeight;
  final double homeCardTallMinHeight;
  final double homeCardTiltDegrees;
  final double homeCardColorMix;
  final double homeCardBlobSize;
  final double homeCardProgressHeight;

  /// Inbox pill grows with the board up to this width (prototype phone frame).
  final double homeInboxPillMaxWidth;

  /// Text scale above this uses a single column with no card tilt.
  final double homeTextScaleSingleColumn;

  /// Decorative store colours; same hexes in light and dark.
  final Map<String, Color> storePalette;

  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;

  static const List<String> storePaletteKeys = <String>[
    'tomato',
    'tangerine',
    'lemon',
    'lime',
    'teal',
    'sky',
    'grape',
    'bubblegum',
  ];

  /// Shared store palette (identical in both themes).
  static const Map<String, Color> storePaletteColors = <String, Color>{
    'tomato': Color(0xFFE5604F),
    'tangerine': Color(0xFFF2994A),
    'lemon': Color(0xFFD9A400),
    'lime': Color(0xFF7DB84A),
    'teal': Color(0xFF2BA6A0),
    'sky': Color(0xFF4A9BE0),
    'grape': Color(0xFF8E6CCB),
    'bubblegum': Color(0xFFE96FA6),
  };

  static const AppTokens light = AppTokens(
    spacing4: 4,
    spacing8: 8,
    spacing12: 12,
    spacing16: 16,
    spacing24: 24,
    spacing32: 32,
    spacing48: 48,
    radiusSm: 8,
    radiusMd: 16,
    radiusLg: 24,
    radiusXl: 28,
    radiusCheckbox: 6,
    radiusPill: 999,
    addItemRadius: 20,
    addItemPadding: 6,
    addItemDockPadding: 12,
    addItemDockPaddingBottom: 10,
    addItemNameMinHeight: 44,
    addItemDetailsMinHeight: 40,
    addItemButtonSize: 48,
    addItemGap: 6,
    addItemFocusRadius: 14,
    addItemDivider: 1,
    homeBoardGap: 12,
    homeBoardRightOffset: 26,
    homeCardMinHeight: 170,
    homeCardTallMinHeight: 230,
    homeCardTiltDegrees: 1,
    homeCardColorMix: 0.38,
    homeCardBlobSize: 96,
    homeCardProgressHeight: 4,
    homeInboxPillMaxWidth: 400,
    homeTextScaleSingleColumn: 1.3,
    storePalette: storePaletteColors,
    success: Color(0xFFA5D5B6),
    onSuccess: Color(0xFF123B24),
    successContainer: Color(0xFFD9EEE0),
    onSuccessContainer: Color(0xFF123B24),
  );

  static const AppTokens dark = AppTokens(
    spacing4: 4,
    spacing8: 8,
    spacing12: 12,
    spacing16: 16,
    spacing24: 24,
    spacing32: 32,
    spacing48: 48,
    radiusSm: 8,
    radiusMd: 16,
    radiusLg: 24,
    radiusXl: 28,
    radiusCheckbox: 6,
    radiusPill: 999,
    addItemRadius: 20,
    addItemPadding: 6,
    addItemDockPadding: 12,
    addItemDockPaddingBottom: 10,
    addItemNameMinHeight: 44,
    addItemDetailsMinHeight: 40,
    addItemButtonSize: 48,
    addItemGap: 6,
    addItemFocusRadius: 14,
    addItemDivider: 1,
    homeBoardGap: 12,
    homeBoardRightOffset: 26,
    homeCardMinHeight: 170,
    homeCardTallMinHeight: 230,
    homeCardTiltDegrees: 1,
    // Slightly less store colour than light so pastel fills stay readable
    // against onSurface / onSurfaceVariant in dark mode (APP-019).
    homeCardColorMix: 0.26,
    homeCardBlobSize: 96,
    homeCardProgressHeight: 4,
    homeInboxPillMaxWidth: 400,
    homeTextScaleSingleColumn: 1.3,
    storePalette: storePaletteColors,
    success: Color(0xFFA5D5B6),
    onSuccess: Color(0xFF123B24),
    successContainer: Color(0xFF1F4A33),
    onSuccessContainer: Color(0xFFD9EEE0),
  );

  Color storeColor(String key) {
    final color = storePalette[key];
    assert(color != null, 'Unknown store palette key: $key');
    return color!;
  }

  /// Store colour mixed into [background] for Home cards (design system 3.1).
  Color homeCardFill(String colorKey, Color background) {
    return Color.lerp(background, storeColor(colorKey), homeCardColorMix)!;
  }

  @override
  AppTokens copyWith({
    double? spacing4,
    double? spacing8,
    double? spacing12,
    double? spacing16,
    double? spacing24,
    double? spacing32,
    double? spacing48,
    double? radiusSm,
    double? radiusMd,
    double? radiusLg,
    double? radiusXl,
    double? radiusCheckbox,
    double? radiusPill,
    double? addItemRadius,
    double? addItemPadding,
    double? addItemDockPadding,
    double? addItemDockPaddingBottom,
    double? addItemNameMinHeight,
    double? addItemDetailsMinHeight,
    double? addItemButtonSize,
    double? addItemGap,
    double? addItemFocusRadius,
    double? addItemDivider,
    double? homeBoardGap,
    double? homeBoardRightOffset,
    double? homeCardMinHeight,
    double? homeCardTallMinHeight,
    double? homeCardTiltDegrees,
    double? homeCardColorMix,
    double? homeCardBlobSize,
    double? homeCardProgressHeight,
    double? homeInboxPillMaxWidth,
    double? homeTextScaleSingleColumn,
    Map<String, Color>? storePalette,
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
  }) {
    return AppTokens(
      spacing4: spacing4 ?? this.spacing4,
      spacing8: spacing8 ?? this.spacing8,
      spacing12: spacing12 ?? this.spacing12,
      spacing16: spacing16 ?? this.spacing16,
      spacing24: spacing24 ?? this.spacing24,
      spacing32: spacing32 ?? this.spacing32,
      spacing48: spacing48 ?? this.spacing48,
      radiusSm: radiusSm ?? this.radiusSm,
      radiusMd: radiusMd ?? this.radiusMd,
      radiusLg: radiusLg ?? this.radiusLg,
      radiusXl: radiusXl ?? this.radiusXl,
      radiusCheckbox: radiusCheckbox ?? this.radiusCheckbox,
      radiusPill: radiusPill ?? this.radiusPill,
      addItemRadius: addItemRadius ?? this.addItemRadius,
      addItemPadding: addItemPadding ?? this.addItemPadding,
      addItemDockPadding: addItemDockPadding ?? this.addItemDockPadding,
      addItemDockPaddingBottom:
          addItemDockPaddingBottom ?? this.addItemDockPaddingBottom,
      addItemNameMinHeight: addItemNameMinHeight ?? this.addItemNameMinHeight,
      addItemDetailsMinHeight:
          addItemDetailsMinHeight ?? this.addItemDetailsMinHeight,
      addItemButtonSize: addItemButtonSize ?? this.addItemButtonSize,
      addItemGap: addItemGap ?? this.addItemGap,
      addItemFocusRadius: addItemFocusRadius ?? this.addItemFocusRadius,
      addItemDivider: addItemDivider ?? this.addItemDivider,
      homeBoardGap: homeBoardGap ?? this.homeBoardGap,
      homeBoardRightOffset: homeBoardRightOffset ?? this.homeBoardRightOffset,
      homeCardMinHeight: homeCardMinHeight ?? this.homeCardMinHeight,
      homeCardTallMinHeight:
          homeCardTallMinHeight ?? this.homeCardTallMinHeight,
      homeCardTiltDegrees: homeCardTiltDegrees ?? this.homeCardTiltDegrees,
      homeCardColorMix: homeCardColorMix ?? this.homeCardColorMix,
      homeCardBlobSize: homeCardBlobSize ?? this.homeCardBlobSize,
      homeCardProgressHeight:
          homeCardProgressHeight ?? this.homeCardProgressHeight,
      homeInboxPillMaxWidth:
          homeInboxPillMaxWidth ?? this.homeInboxPillMaxWidth,
      homeTextScaleSingleColumn:
          homeTextScaleSingleColumn ?? this.homeTextScaleSingleColumn,
      storePalette: storePalette ?? this.storePalette,
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
    );
  }

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) {
      return this;
    }
    return AppTokens(
      spacing4: lerpDouble(spacing4, other.spacing4, t)!,
      spacing8: lerpDouble(spacing8, other.spacing8, t)!,
      spacing12: lerpDouble(spacing12, other.spacing12, t)!,
      spacing16: lerpDouble(spacing16, other.spacing16, t)!,
      spacing24: lerpDouble(spacing24, other.spacing24, t)!,
      spacing32: lerpDouble(spacing32, other.spacing32, t)!,
      spacing48: lerpDouble(spacing48, other.spacing48, t)!,
      radiusSm: lerpDouble(radiusSm, other.radiusSm, t)!,
      radiusMd: lerpDouble(radiusMd, other.radiusMd, t)!,
      radiusLg: lerpDouble(radiusLg, other.radiusLg, t)!,
      radiusXl: lerpDouble(radiusXl, other.radiusXl, t)!,
      radiusCheckbox: lerpDouble(radiusCheckbox, other.radiusCheckbox, t)!,
      radiusPill: lerpDouble(radiusPill, other.radiusPill, t)!,
      addItemRadius: lerpDouble(addItemRadius, other.addItemRadius, t)!,
      addItemPadding: lerpDouble(addItemPadding, other.addItemPadding, t)!,
      addItemDockPadding: lerpDouble(
        addItemDockPadding,
        other.addItemDockPadding,
        t,
      )!,
      addItemDockPaddingBottom: lerpDouble(
        addItemDockPaddingBottom,
        other.addItemDockPaddingBottom,
        t,
      )!,
      addItemNameMinHeight: lerpDouble(
        addItemNameMinHeight,
        other.addItemNameMinHeight,
        t,
      )!,
      addItemDetailsMinHeight: lerpDouble(
        addItemDetailsMinHeight,
        other.addItemDetailsMinHeight,
        t,
      )!,
      addItemButtonSize: lerpDouble(
        addItemButtonSize,
        other.addItemButtonSize,
        t,
      )!,
      addItemGap: lerpDouble(addItemGap, other.addItemGap, t)!,
      addItemFocusRadius: lerpDouble(
        addItemFocusRadius,
        other.addItemFocusRadius,
        t,
      )!,
      addItemDivider: lerpDouble(addItemDivider, other.addItemDivider, t)!,
      homeBoardGap: lerpDouble(homeBoardGap, other.homeBoardGap, t)!,
      homeBoardRightOffset: lerpDouble(
        homeBoardRightOffset,
        other.homeBoardRightOffset,
        t,
      )!,
      homeCardMinHeight: lerpDouble(
        homeCardMinHeight,
        other.homeCardMinHeight,
        t,
      )!,
      homeCardTallMinHeight: lerpDouble(
        homeCardTallMinHeight,
        other.homeCardTallMinHeight,
        t,
      )!,
      homeCardTiltDegrees: lerpDouble(
        homeCardTiltDegrees,
        other.homeCardTiltDegrees,
        t,
      )!,
      homeCardColorMix: lerpDouble(
        homeCardColorMix,
        other.homeCardColorMix,
        t,
      )!,
      homeCardBlobSize: lerpDouble(
        homeCardBlobSize,
        other.homeCardBlobSize,
        t,
      )!,
      homeCardProgressHeight: lerpDouble(
        homeCardProgressHeight,
        other.homeCardProgressHeight,
        t,
      )!,
      homeInboxPillMaxWidth: lerpDouble(
        homeInboxPillMaxWidth,
        other.homeInboxPillMaxWidth,
        t,
      )!,
      homeTextScaleSingleColumn: lerpDouble(
        homeTextScaleSingleColumn,
        other.homeTextScaleSingleColumn,
        t,
      )!,
      storePalette: <String, Color>{
        for (final key in storePaletteKeys)
          key: Color.lerp(storePalette[key], other.storePalette[key], t)!,
      },
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      onSuccessContainer: Color.lerp(
        onSuccessContainer,
        other.onSuccessContainer,
        t,
      )!,
    );
  }
}
