import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../core/oklab_color.dart';
import '../core/theme.dart';
import '../providers/theme_provider.dart';
import 'ui/app_button.dart';
import 'ui/app_dialog.dart';

/// Unified dialog for customizing primary/secondary OKLAB gradient colors.
class CustomPaletteDialog extends ConsumerStatefulWidget {
  const CustomPaletteDialog({super.key});

  static Future<void> show(BuildContext context) {
    return AppDialog.show<void>(
      context,
      builder: (_) => const CustomPaletteDialog(),
    );
  }

  @override
  ConsumerState<CustomPaletteDialog> createState() =>
      _CustomPaletteDialogState();
}

class _CustomPaletteDialogState extends ConsumerState<CustomPaletteDialog> {
  static const List<Color> _colorOptions = [
    Color(0xFFE60023), // Ruby
    Color(0xFFFF4D6D), // Coral
    Color(0xFFFF5722), // Deep Orange
    Color(0xFFFF9800), // Amber
    Color(0xFFFFC107), // Gold
    Color(0xFF84CC16), // Lime
    Color(0xFF10B981), // Emerald
    Color(0xFF06D6A0), // Mint
    Color(0xFF06B6D4), // Cyan
    Color(0xFF0EA5E9), // Sky Blue
    Color(0xFF3B82F6), // Blue
    Color(0xFF6366F1), // Indigo
    Color(0xFF7C3AED), // Purple
    Color(0xFFD946EF), // Fuchsia
    Color(0xFFEC4899), // Hot Pink
    Color(0xFF334155), // Slate
  ];

  late Color _selectedStart;
  late Color _selectedEnd;

  @override
  void initState() {
    super.initState();
    final themeState = ref.read(themeProvider);
    _selectedStart = themeState.primaryColor;
    _selectedEnd = themeState.secondaryColor;
  }

  Widget _buildSwatchGrid({
    required Color selected,
    required ValueChanged<Color> onSelect,
    required bool isDark,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _colorOptions.map((color) {
        final isChosen = selected.toARGB32() == color.toARGB32();
        return GestureDetector(
          onTap: () => onSelect(color),
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: isChosen
                  ? Border.all(
                      color: AppPalette.textPrimary(isDark),
                      width: 2.0,
                    )
                  : null,
            ),
            child: isChosen
                ? Icon(
                    Icons.check_rounded,
                    size: AppDimensions.iconSmall,
                    color: readableOnColor(color),
                  )
                : null,
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final previewGradient = OklabGradient.linear(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [_selectedStart, _selectedEnd],
    );
    final midColor = OklabColor.lerpColor(_selectedStart, _selectedEnd, 0.5);

    return AppDialog(
      title: AppStrings.customPalette,
      icon: Icons.palette_outlined,
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Live OKLAB Gradient Preview
            Container(
              height: 64,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: AppDimensions.nestedBorderRadius(
                  AppDimensions.dialogRadius,
                  12,
                ),
                gradient: previewGradient,
              ),
              alignment: Alignment.center,
              child: Text(
                AppStrings.preview,
                style: TextStyle(
                  color: readableOnColor(midColor),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 16),

            Text(
              AppStrings.startColorTopLeft,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppPalette.textSecondary(isDark),
              ),
            ),
            const SizedBox(height: 8),
            _buildSwatchGrid(
              selected: _selectedStart,
              isDark: isDark,
              onSelect: (c) => setState(() => _selectedStart = c),
            ),
            const SizedBox(height: 16),

            Text(
              AppStrings.endColorBottomRight,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppPalette.textSecondary(isDark),
              ),
            ),
            const SizedBox(height: 8),
            _buildSwatchGrid(
              selected: _selectedEnd,
              isDark: isDark,
              onSelect: (c) => setState(() => _selectedEnd = c),
            ),
          ],
        ),
      ),
      actions: [
        AppButton.ghost(
          label: AppStrings.cancel,
          size: AppButtonSize.small,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton.primary(
          label: AppStrings.applyPalette,
          size: AppButtonSize.small,
          onPressed: () {
            ref.read(themeProvider.notifier).setCustomColors(
              primary: _selectedStart,
              secondary: _selectedEnd,
            );
            Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}
