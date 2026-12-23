import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_dimensions.dart';
import '../../core/theme.dart';
import '../../providers/theme_provider.dart';
import 'screen_space_gradient.dart';

enum AppButtonVariant { primary, secondary, destructive, ghost }

enum AppButtonSize { small, medium, large }

/// Unified tactile button with zero colored glows, crisp 1px specular edge on
/// primary actions (via [ScreenSpaceGradientBox]), and uniform 4px sizing.
class AppButton extends ConsumerStatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final bool isLoading;
  final bool expanded;
  final bool pill;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.medium,
    this.isLoading = false,
    this.expanded = false,
    this.pill = false,
  });

  const AppButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.size = AppButtonSize.medium,
    this.isLoading = false,
    this.expanded = false,
    this.pill = false,
  }) : variant = AppButtonVariant.primary;

  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.size = AppButtonSize.medium,
    this.isLoading = false,
    this.expanded = false,
    this.pill = false,
  }) : variant = AppButtonVariant.secondary;

  const AppButton.destructive({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.size = AppButtonSize.medium,
    this.isLoading = false,
    this.expanded = false,
    this.pill = false,
  }) : variant = AppButtonVariant.destructive;

  const AppButton.ghost({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.size = AppButtonSize.medium,
    this.isLoading = false,
    this.expanded = false,
    this.pill = false,
  }) : variant = AppButtonVariant.ghost;

  @override
  ConsumerState<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends ConsumerState<AppButton> {
  bool _pressed = false;

  double get _height {
    switch (widget.size) {
      case AppButtonSize.small:
        return AppDimensions.buttonHeightSmall;
      case AppButtonSize.medium:
        return AppDimensions.buttonHeight;
      case AppButtonSize.large:
        return AppDimensions.buttonHeightLarge;
    }
  }

  EdgeInsets get _padding {
    switch (widget.size) {
      case AppButtonSize.small:
        return const EdgeInsets.symmetric(horizontal: 12);
      case AppButtonSize.medium:
        return const EdgeInsets.symmetric(horizontal: 16);
      case AppButtonSize.large:
        return const EdgeInsets.symmetric(horizontal: 20);
    }
  }

  BorderRadius get _radius {
    if (widget.pill) return BorderRadius.circular(999);
    switch (widget.size) {
      case AppButtonSize.small:
        return AppDimensions.buttonBorderRadiusSmall;
      case AppButtonSize.medium:
      case AppButtonSize.large:
        return AppDimensions.buttonBorderRadius;
    }
  }

  double get _fontSize => widget.size == AppButtonSize.small ? 13 : 14;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeState = ref.watch(themeProvider);
    final isEnabled = widget.onPressed != null && !widget.isLoading;

    final Color foreground;
    switch (widget.variant) {
      case AppButtonVariant.primary:
        foreground = isEnabled
            ? themeState.onPrimaryColor
            : AppPalette.textMuted(isDark);
      case AppButtonVariant.secondary:
        foreground = isEnabled
            ? AppPalette.textPrimary(isDark)
            : AppPalette.textMuted(isDark);
      case AppButtonVariant.destructive:
        foreground = isEnabled
            ? AppPalette.negative(isDark)
            : AppPalette.textMuted(isDark);
      case AppButtonVariant.ghost:
        foreground = isEnabled
            ? AppPalette.textSecondary(isDark)
            : AppPalette.textMuted(isDark);
    }

    final content = Row(
      mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.isLoading)
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(foreground),
            ),
          )
        else ...[
          if (widget.icon != null) ...[
            Icon(widget.icon, size: AppDimensions.iconStandard, color: foreground),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: _fontSize,
                fontWeight: FontWeight.w600,
                color: foreground,
                letterSpacing: 0.0,
              ),
            ),
          ),
        ],
      ],
    );

    final inner = Container(
      height: _height,
      padding: _padding,
      alignment: Alignment.center,
      child: content,
    );

    Widget surface;
    switch (widget.variant) {
      case AppButtonVariant.primary:
        if (isEnabled) {
          surface = ScreenSpaceGradientBox(
            borderRadius: _radius,
            showSpecularHighlight: true,
            child: inner,
          );
        } else {
          surface = Container(
            decoration: BoxDecoration(
              color: AppPalette.raised(isDark),
              borderRadius: _radius,
            ),
            child: inner,
          );
        }
      case AppButtonVariant.secondary:
        surface = Container(
          decoration: BoxDecoration(
            color: AppPalette.raised(isDark),
            borderRadius: _radius,
          ),
          child: inner,
        );
      case AppButtonVariant.destructive:
        final neg = AppPalette.negative(isDark);
        surface = Container(
          decoration: BoxDecoration(
            color: neg.withValues(alpha: isEnabled ? 0.14 : 0.06),
            borderRadius: _radius,
          ),
          child: inner,
        );
      case AppButtonVariant.ghost:
        surface = inner;
    }

    final interactive = Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: _radius,
        onTap: isEnabled ? widget.onPressed : null,
        onHighlightChanged: (v) {
          if (mounted) setState(() => _pressed = v);
        },
        child: surface,
      ),
    );

    return AnimatedScale(
      scale: _pressed ? AppMotion.pressScale : 1.0,
      duration: AppMotion.fast,
      curve: AppMotion.curve,
      child: widget.expanded
          ? SizedBox(width: double.infinity, child: interactive)
          : interactive,
    );
  }
}
