import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../providers/settings_provider.dart';
import 'ui/app_controls.dart';
import 'ui/app_modal_sheet.dart';

/// Unified modal bottom sheet for switching interface language.
class LanguageSelectorSheet extends ConsumerWidget {
  const LanguageSelectorSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppModalSheet.show<void>(
      context,
      builder: (_) => const LanguageSelectorSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLang = ref.watch(settingsProvider).language;

    return AppModalSheet(
      title: AppStrings.selectLanguage,
      icon: Icons.translate_rounded,
      bodyPadding: AppDimensions.sheetBodyPadding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < AppLanguage.values.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            AppCheckRow(
              title: AppLanguage.values[i].displayName,
              isChecked: AppLanguage.values[i] == currentLang,
              filled: true,
              onTap: () {
                HapticFeedback.selectionClick();
                ref
                    .read(settingsProvider.notifier)
                    .setLanguage(AppLanguage.values[i]);
                Navigator.of(context).pop();
              },
            ),
          ],
        ],
      ),
    );
  }
}
