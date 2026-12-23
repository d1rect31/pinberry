import 'package:flutter/material.dart';

/// Centralized 4px-grid dimension tokens and nested radii for Pinberry.
class AppDimensions {
  AppDimensions._();

  // ---------------------------------------------------------------------------
  // 0. Base 4px Spacing Scale
  // ---------------------------------------------------------------------------
  static const double space4 = 4.0;
  static const double space8 = 8.0;
  static const double space12 = 12.0;
  static const double space16 = 16.0;
  static const double space20 = 20.0;
  static const double space24 = 24.0;
  static const double space32 = 32.0;
  static const double space48 = 48.0;

  // ---------------------------------------------------------------------------
  // 1. Buttons
  // ---------------------------------------------------------------------------
  static const double buttonHeight = 44.0;
  static const double buttonHeightLarge = 48.0;
  static const double buttonHeightSmall = 36.0;

  static const double buttonRadius = 12.0;
  static const double buttonRadiusPill = 24.0;
  static const double buttonRadiusSmall = 8.0;

  static const EdgeInsets buttonPadding = EdgeInsets.symmetric(
    horizontal: 16.0,
    vertical: 12.0,
  );
  static const EdgeInsets buttonPaddingSmall = EdgeInsets.symmetric(
    horizontal: 12.0,
    vertical: 8.0,
  );
  static const EdgeInsets buttonPaddingDialog = EdgeInsets.symmetric(
    horizontal: 16.0,
    vertical: 10.0,
  );

  static final BorderRadius buttonBorderRadius =
      BorderRadius.circular(buttonRadius);
  static final BorderRadius buttonBorderRadiusPill =
      BorderRadius.circular(buttonRadiusPill);
  static final BorderRadius buttonBorderRadiusSmall =
      BorderRadius.circular(buttonRadiusSmall);

  // ---------------------------------------------------------------------------
  // 2. Cards, Pins & Surfaces (concentric nested radius: outer - padding)
  // ---------------------------------------------------------------------------
  static const double pinRadius = 10.0;
  static const double cardRadius = 16.0;
  static const double cardRadiusLarge = 16.0;
  static const double cardRadiusExtraLarge = 20.0;

  static const EdgeInsets cardPadding = EdgeInsets.all(16.0);
  static const EdgeInsets cardPaddingLarge = EdgeInsets.all(20.0);
  static const EdgeInsets cardPaddingCompact = EdgeInsets.all(12.0);

  static const double cardShadowBlur = 12.0;
  static const Offset cardShadowOffset = Offset(0, 4);

  static final BorderRadius pinBorderRadius =
      BorderRadius.circular(pinRadius);
  static final BorderRadius cardBorderRadius =
      BorderRadius.circular(cardRadius);
  static final BorderRadius cardBorderRadiusLarge =
      BorderRadius.circular(cardRadiusLarge);
  static final BorderRadius cardBorderRadiusExtraLarge =
      BorderRadius.circular(cardRadiusExtraLarge);

  /// Concentric nested radius (`Outer R - Padding`) for padded inner elements.
  static double nestedRadius(double outer, double padding, {double min = 6.0}) {
    final r = outer - padding;
    return r > min ? r : min;
  }

  static BorderRadius nestedBorderRadius(
    double outer,
    double padding, {
    double min = 6.0,
  }) => BorderRadius.circular(nestedRadius(outer, padding, min: min));

  // ---------------------------------------------------------------------------
  // 3. Bottom Sheets (Modals)
  // ---------------------------------------------------------------------------
  static const double sheetRadius = 20.0;
  static const double sheetDragHandleWidth = 36.0;
  static const double sheetDragHandleHeight = 4.0;
  static const double sheetDragHandleRadius = 2.0;

  static const EdgeInsets sheetDragHandleMargin =
      EdgeInsets.only(top: 12.0, bottom: 8.0);
  static const EdgeInsets sheetHeaderPadding = EdgeInsets.symmetric(
    horizontal: 20.0,
    vertical: 12.0,
  );
  static const EdgeInsets sheetBodyPadding =
      EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 20.0);

  static const BorderRadius sheetTopBorderRadius = BorderRadius.vertical(
    top: Radius.circular(sheetRadius),
  );
  static final BorderRadius sheetDragHandleBorderRadius =
      BorderRadius.circular(sheetDragHandleRadius);

  // ---------------------------------------------------------------------------
  // 4. Dialogs
  // ---------------------------------------------------------------------------
  static const double dialogRadius = 20.0;
  static const double dialogMaxWidth = 360.0;

  static const EdgeInsets dialogTitlePadding =
      EdgeInsets.fromLTRB(20.0, 20.0, 20.0, 8.0);
  static const EdgeInsets dialogContentPadding =
      EdgeInsets.fromLTRB(20.0, 0.0, 20.0, 16.0);
  static const EdgeInsets dialogActionsPadding =
      EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 16.0);

  static final BorderRadius dialogBorderRadius =
      BorderRadius.circular(dialogRadius);

  // ---------------------------------------------------------------------------
  // 5. Form Fields & Inputs
  // ---------------------------------------------------------------------------
  static const double inputRadius = 12.0;
  static const double inputRadiusLarge = 12.0;

  static const EdgeInsets inputPadding = EdgeInsets.symmetric(
    horizontal: 16.0,
    vertical: 12.0,
  );
  static const EdgeInsets inputPaddingCompact = EdgeInsets.symmetric(
    horizontal: 12.0,
    vertical: 4.0,
  );

  static final BorderRadius inputBorderRadius =
      BorderRadius.circular(inputRadius);
  static final BorderRadius inputBorderRadiusLarge =
      BorderRadius.circular(inputRadiusLarge);

  // ---------------------------------------------------------------------------
  // 6. Chips, Badges & Tags
  // ---------------------------------------------------------------------------
  static const double chipRadius = 8.0;
  static const EdgeInsets chipPadding = EdgeInsets.symmetric(
    horizontal: 12.0,
    vertical: 6.0,
  );

  static const double badgeRadius = 8.0;
  static const EdgeInsets badgePadding = EdgeInsets.symmetric(
    horizontal: 8.0,
    vertical: 4.0,
  );

  static const double tagSpacing = 8.0;
  static const double tagRunSpacing = 8.0;

  static final BorderRadius chipBorderRadius =
      BorderRadius.circular(chipRadius);
  static final BorderRadius badgeBorderRadius =
      BorderRadius.circular(badgeRadius);

  // ---------------------------------------------------------------------------
  // 7. Checkmarks & Indicators
  // ---------------------------------------------------------------------------
  static const double indicatorSize = 20.0;
  static const double indicatorIconSize = 14.0;
  static const double indicatorBorderWidth = 1.5;

  static const EdgeInsets settingsRowPadding = EdgeInsets.symmetric(
    vertical: 12.0,
    horizontal: 16.0,
  );

  // ---------------------------------------------------------------------------
  // 8. Avatars
  // ---------------------------------------------------------------------------
  static const double avatarSizeSmall = 28.0;
  static const double avatarSizeMedium = 32.0;
  static const double avatarSizeLarge = 72.0;
  static const double avatarCameraBadgeSize = 24.0;

  // ---------------------------------------------------------------------------
  // 9. Icons (uniform stroke & scale)
  // ---------------------------------------------------------------------------
  static const double iconSmall = 16.0;
  static const double iconMedium = 16.0;
  static const double iconStandard = 18.0;
  static const double iconLarge = 20.0;
  static const double iconHero = 36.0;

  // ---------------------------------------------------------------------------
  // 10. Screen & Layout Spacing
  // ---------------------------------------------------------------------------
  static const double appBarHeight = 56.0;
  static const double screenPaddingHorizontal = 16.0;
  static const double screenPaddingVertical = 16.0;

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: screenPaddingHorizontal,
    vertical: screenPaddingVertical,
  );

  static const double sectionSpacing = 24.0;
  static const double sectionSpacingLarge = 32.0;
  static const double itemSpacing = 12.0;
  static const double itemSpacingSmall = 8.0;
  static const double compactSpacing = 4.0;

  // ---------------------------------------------------------------------------
  // 11. Grids & Aspect Ratios
  // ---------------------------------------------------------------------------
  static const double gridSpacing = 8.0;
  static const double gridFeedSpacing = 8.0;

  static const EdgeInsets gridFeedPadding = EdgeInsets.symmetric(
    horizontal: 8.0,
    vertical: 8.0,
  );

  static const double gridAspectRatioSquare = 1.0;
  static const double gridAspectRatioPreset = 1.1;
}
