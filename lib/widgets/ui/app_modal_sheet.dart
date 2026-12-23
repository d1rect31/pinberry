import 'package:flutter/material.dart';

import '../../core/app_dimensions.dart';
import '../../core/theme.dart';
import 'glass_surface.dart';

/// Unified frosted bottom sheet shell with directional glass outline and
/// blur-safe route transitions (animates blur sigma `0 -> 14` directly).
class AppModalSheet extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Color? iconColor;
  final Widget? leading;
  final Widget? trailing;
  final Widget child;
  final Widget? footer;
  final double maxHeightFraction;
  final bool showDivider;
  final bool shrinkWrap;
  final EdgeInsetsGeometry? bodyPadding;

  const AppModalSheet({
    super.key,
    required this.title,
    this.icon,
    this.iconColor,
    this.leading,
    this.trailing,
    required this.child,
    this.footer,
    this.maxHeightFraction = 0.85,
    this.showDivider = false,
    this.shrinkWrap = true,
    this.bodyPadding,
  });

  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool isScrollControlled = true,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: builder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppPalette.textPrimary(isDark);
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final routeAnim = ModalRoute.of(context)?.animation;

    final sheetColumn = SafeArea(
      top: false,
      child: Column(
        mainAxisSize: shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: AppDimensions.sheetDragHandleMargin,
              width: AppDimensions.sheetDragHandleWidth,
              height: AppDimensions.sheetDragHandleHeight,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.22)
                    : Colors.black.withValues(alpha: 0.18),
                borderRadius: AppDimensions.sheetDragHandleBorderRadius,
              ),
            ),
          ),

          // Header
          Padding(
            padding: AppDimensions.sheetHeaderPadding,
            child: Row(
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: 8),
                ] else if (icon != null) ...[
                  Icon(
                    icon,
                    size: AppDimensions.iconStandard,
                    color: iconColor ?? Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign:
                        leading != null ? TextAlign.center : TextAlign.start,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: primaryText,
                      letterSpacing: 0.0,
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  trailing!,
                ],
              ],
            ),
          ),

          if (showDivider) const Divider(height: 1),

          // Body
          if (shrinkWrap)
            Flexible(
              child: bodyPadding != null
                  ? Padding(padding: bodyPadding!, child: child)
                  : child,
            )
          else
            Expanded(
              child: bodyPadding != null
                  ? Padding(padding: bodyPadding!, child: child)
                  : child,
            ),

          // Optional footer bar
          if (footer != null) ...[
            if (showDivider) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: footer!,
            ),
          ],
        ],
      ),
    );

    Widget glassSheet;
    if (routeAnim != null) {
      glassSheet = AnimatedBuilder(
        animation: routeAnim,
        builder: (context, _) => GlassSurface(
          borderRadius: AppDimensions.sheetTopBorderRadius,
          blurSigma: 14,
          opacity: isDark ? 0.88 : 0.94,
          borderStyle: GlassBorderStyle.gradient,
          listenToTransitionScope: false,
          transitionProgress: routeAnim.value,
          child: sheetColumn,
        ),
      );
    } else {
      glassSheet = GlassSurface(
        borderRadius: AppDimensions.sheetTopBorderRadius,
        blurSigma: 14,
        opacity: isDark ? 0.88 : 0.94,
        borderStyle: GlassBorderStyle.gradient,
        listenToTransitionScope: false,
        transitionProgress: 1.0,
        child: sheetColumn,
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * maxHeightFraction,
        ),
        child: glassSheet,
      ),
    );
  }
}
