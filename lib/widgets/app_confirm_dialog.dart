import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/theme.dart';
import 'ui/app_button.dart';
import 'ui/app_dialog.dart';

class AppConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final String? cancelLabel;
  final bool isDestructive;

  const AppConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmLabel = 'Confirm',
    this.cancelLabel,
    this.isDestructive = false,
  });

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    String? cancelLabel,
    bool isDestructive = false,
  }) async {
    final result = await AppDialog.show<bool>(
      context,
      builder: (ctx) => AppConfirmDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel ?? AppStrings.cancel,
        isDestructive: isDestructive,
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppDialog(
      title: title,
      content: Text(
        message,
        style: TextStyle(
          fontSize: 14,
          height: 1.45,
          color: AppPalette.textSecondary(isDark),
        ),
      ),
      actions: [
        AppButton.ghost(
          label: cancelLabel ?? AppStrings.cancel,
          size: AppButtonSize.small,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        isDestructive
            ? AppButton.destructive(
                label: confirmLabel,
                size: AppButtonSize.small,
                onPressed: () => Navigator.of(context).pop(true),
              )
            : AppButton.primary(
                label: confirmLabel,
                size: AppButtonSize.small,
                onPressed: () => Navigator.of(context).pop(true),
              ),
      ],
    );
  }
}
