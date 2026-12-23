import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_dimensions.dart';
import '../../core/theme.dart';
import '../../providers/theme_provider.dart';
import 'screen_space_gradient.dart';

/// Unified cool-slate grouped section container (borderless by default).
class AppSectionCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final bool showBorder;

  const AppSectionCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius,
    this.showBorder = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: AppPalette.card(isDark),
        borderRadius: borderRadius ?? AppDimensions.cardBorderRadius,
        border: showBorder ? Border.all(color: AppPalette.border(isDark)) : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// Circular checkmark indicator filled with the active screen-space OKLAB gradient.
class AppCheckIndicator extends ConsumerWidget {
  final bool isChecked;
  final double size;

  const AppCheckIndicator({
    super.key,
    required this.isChecked,
    this.size = AppDimensions.indicatorSize,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeState = ref.watch(themeProvider);

    if (isChecked) {
      return SizedBox(
        width: size,
        height: size,
        child: ScreenSpaceGradientBox(
          shape: BoxShape.circle,
          showSpecularHighlight: true,
          child: Center(
            child: Icon(
              Icons.check_rounded,
              size: size * 0.68,
              color: themeState.onPrimaryColor,
            ),
          ),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.28)
              : Colors.black.withValues(alpha: 0.24),
          width: AppDimensions.indicatorBorderWidth,
        ),
      ),
    );
  }
}

/// Uniform toggle/filter row with aligned icon, label, optional badge, and
/// leading or trailing [AppCheckIndicator].
class AppCheckRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? badge;
  final bool isChecked;
  final bool checkmarkLeading;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final bool filled;
  final bool enabled;

  const AppCheckRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.badge,
    required this.isChecked,
    this.checkmarkLeading = false,
    required this.onTap,
    this.padding,
    this.filled = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mutedText = AppPalette.textMuted(isDark);
    final primaryText = enabled ? AppPalette.textPrimary(isDark) : mutedText;
    final secondaryText = enabled ? AppPalette.textSecondary(isDark) : mutedText;
    final accent = enabled ? Theme.of(context).colorScheme.primary : mutedText;

    final rowContent = Row(
      children: [
        if (checkmarkLeading) ...[
          AppCheckIndicator(isChecked: isChecked),
          const SizedBox(width: 12),
        ],
        if (icon != null && !checkmarkLeading) ...[
          Icon(
            icon,
            size: AppDimensions.iconStandard,
            color: isChecked ? accent : secondaryText,
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: isChecked ? FontWeight.w600 : FontWeight.w500,
                        color: primaryText,
                      ),
                    ),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: 8),
                    badge!,
                  ],
                ],
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(fontSize: 12, color: secondaryText),
                ),
              ],
            ],
          ),
        ),
        if (icon != null && checkmarkLeading) ...[
          const SizedBox(width: 12),
          Icon(
            icon,
            size: AppDimensions.iconStandard,
            color: isChecked ? accent : secondaryText,
          ),
        ],
        if (!checkmarkLeading) ...[
          const SizedBox(width: 12),
          AppCheckIndicator(isChecked: isChecked),
        ],
      ],
    );

    final child = Padding(
      padding: padding ?? AppDimensions.settingsRowPadding,
      child: rowContent,
    );

    if (filled) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppDimensions.buttonBorderRadius,
          onTap: enabled ? onTap : null,
          child: Container(
            decoration: BoxDecoration(
              color: (isChecked && enabled)
                  ? accent.withValues(alpha: isDark ? 0.16 : 0.12)
                  : AppPalette.raised(isDark),
              borderRadius: AppDimensions.buttonBorderRadius,
            ),
            child: child,
          ),
        ),
      );
    }

    return InkWell(
      borderRadius: AppDimensions.chipBorderRadius,
      onTap: enabled ? onTap : null,
      child: child,
    );
  }
}

/// Uniform settings navigation row (aligned icon, label, trailing value, chevron).
class AppSettingsRow extends StatelessWidget {
  final String title;
  final IconData? icon;
  final String? valueText;
  final VoidCallback onTap;
  final EdgeInsetsGeometry? padding;

  const AppSettingsRow({
    super.key,
    required this.title,
    this.icon,
    this.valueText,
    required this.onTap,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppPalette.textPrimary(isDark);
    final secondaryText = AppPalette.textSecondary(isDark);
    final accent = Theme.of(context).colorScheme.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: AppDimensions.chipBorderRadius,
      child: Padding(
        padding: padding ?? AppDimensions.settingsRowPadding,
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: AppDimensions.iconStandard,
                color: secondaryText,
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: primaryText,
                ),
              ),
            ),
            if (valueText != null) ...[
              Text(
                valueText!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: accent,
                ),
              ),
              const SizedBox(width: 4),
            ],
            Icon(
              Icons.chevron_right_rounded,
              size: AppDimensions.iconStandard,
              color: AppPalette.textMuted(isDark),
            ),
          ],
        ),
      ),
    );
  }
}

/// Quiet uniform borderless slate tag chip (8px radius, optional `#` and remove).
class AppTagChip extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final bool showHash;

  const AppTagChip({
    super.key,
    required this.label,
    this.onTap,
    this.onRemove,
    this.showHash = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = Theme.of(context).colorScheme.primary;
    final primaryText = AppPalette.textPrimary(isDark);

    final chip = Container(
      padding: EdgeInsets.fromLTRB(10, 6, onRemove != null ? 6 : 10, 6),
      decoration: BoxDecoration(
        color: AppPalette.raised(isDark),
        borderRadius: AppDimensions.chipBorderRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showHash) ...[
            Text(
              '#',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: accent,
              ),
            ),
            const SizedBox(width: 2),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: primaryText,
            ),
          ),
          if (onRemove != null) ...[
            const SizedBox(width: 6),
            GestureDetector(
              onTap: onRemove,
              child: Icon(
                Icons.close_rounded,
                size: 14,
                color: AppPalette.textMuted(isDark),
              ),
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return chip;

    return InkWell(
      onTap: onTap,
      borderRadius: AppDimensions.chipBorderRadius,
      child: chip,
    );
  }
}

/// Uniform floating toast helper replacing ad-hoc SnackBar styling.
class AppSnackBar {
  AppSnackBar._();

  static void show(
    BuildContext context,
    String message, {
    bool isError = false,
    bool isSuccess = false,
    Duration duration = const Duration(seconds: 2),
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final Color bg = isDark ? AppPalette.raised(isDark) : AppPalette.card(isDark);
    final Color fg = AppPalette.textPrimary(isDark);
    final IconData? icon = isError
        ? Icons.error_outline_rounded
        : (isSuccess ? Icons.check_circle_outline_rounded : null);
    final Color iconColor = isError
        ? AppPalette.negative(isDark)
        : (isSuccess ? AppPalette.positive(isDark) : AppPalette.textSecondary(isDark));

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          elevation: 6,
          duration: duration,
          backgroundColor: bg,
          shape: RoundedRectangleBorder(
            borderRadius: AppDimensions.buttonBorderRadius,
          ),
          content: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: AppDimensions.iconStandard, color: iconColor),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }
}
