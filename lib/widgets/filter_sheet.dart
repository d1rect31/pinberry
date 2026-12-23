import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_strings.dart';
import '../core/theme.dart';
import '../providers/pins_provider.dart';
import 'ui/app_button.dart';
import 'ui/app_controls.dart';
import 'ui/app_modal_sheet.dart';

class FilterSheet extends ConsumerStatefulWidget {
  final FilterConfig? initialConfig;
  final bool showAlbumsOption;

  const FilterSheet({
    super.key,
    this.initialConfig,
    this.showAlbumsOption = true,
  });

  static Future<FilterConfig?> show(
    BuildContext context, {
    FilterConfig? initialConfig,
    bool showAlbumsOption = true,
  }) {
    return AppModalSheet.show<FilterConfig>(
      context,
      builder: (_) => FilterSheet(
        initialConfig: initialConfig,
        showAlbumsOption: showAlbumsOption,
      ),
    );
  }

  @override
  ConsumerState<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<FilterSheet> {
  late FilterConfig _config;

  @override
  void initState() {
    super.initState();
    _config = widget.initialConfig ?? ref.read(pinsProvider).filterConfig;
  }

  bool get _hasAnySelection {
    return _config.sortOrder != null ||
        _config.filterPhotos ||
        _config.filterVideos ||
        _config.filterAlbums ||
        _config.filterLiked ||
        _config.filterHidden;
  }

  void _toggleSort(PinSortOrder order) {
    HapticFeedback.selectionClick();
    setState(() {
      _config = _config.copyWith(
        sortOrder: () => _config.sortOrder == order ? null : order,
      );
    });
  }

  void _reset() {
    HapticFeedback.lightImpact();
    setState(() => _config = const FilterConfig());
  }

  void _apply() {
    HapticFeedback.mediumImpact();
    if (widget.initialConfig == null) {
      ref.read(pinsProvider.notifier).setFilterConfig(_config);
    }
    Navigator.of(context).pop(_config);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppModalSheet(
      title: AppStrings.filter,
      icon: Icons.tune_rounded,
      trailing: _hasAnySelection
          ? TextButton(
              style: TextButton.styleFrom(
                foregroundColor: AppPalette.negative(isDark),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: _reset,
              child: Text(
                AppStrings.reset,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            )
          : null,
      footer: AppButton.primary(
        label: AppStrings.applyFilters,
        expanded: true,
        onPressed: _apply,
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            AppCheckRow(
              title: AppStrings.newestFirst,
              icon: Icons.arrow_downward_rounded,
              isChecked: _config.sortOrder == PinSortOrder.newest,
              checkmarkLeading: true,
              filled: true,
              onTap: () => _toggleSort(PinSortOrder.newest),
            ),
            const SizedBox(height: 8),
            AppCheckRow(
              title: AppStrings.oldestFirst,
              icon: Icons.arrow_upward_rounded,
              isChecked: _config.sortOrder == PinSortOrder.oldest,
              checkmarkLeading: true,
              filled: true,
              onTap: () => _toggleSort(PinSortOrder.oldest),
            ),
            const SizedBox(height: 8),
            AppCheckRow(
              title: AppStrings.photos,
              icon: Icons.image_outlined,
              isChecked: _config.filterPhotos,
              checkmarkLeading: true,
              filled: true,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _config = _config.copyWith(filterPhotos: !_config.filterPhotos);
                });
              },
            ),
            const SizedBox(height: 8),
            AppCheckRow(
              title: AppStrings.videos,
              icon: Icons.videocam_outlined,
              isChecked: _config.filterVideos,
              checkmarkLeading: true,
              filled: true,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _config = _config.copyWith(filterVideos: !_config.filterVideos);
                });
              },
            ),
            if (widget.showAlbumsOption) ...[
              const SizedBox(height: 8),
              AppCheckRow(
                title: AppStrings.albums,
                icon: Icons.collections_outlined,
                isChecked: _config.filterAlbums,
                checkmarkLeading: true,
                filled: true,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _config =
                        _config.copyWith(filterAlbums: !_config.filterAlbums);
                  });
                },
              ),
            ],
            const SizedBox(height: 8),
            AppCheckRow(
              title: AppStrings.liked,
              icon: Icons.favorite_outline_rounded,
              isChecked: _config.filterLiked,
              checkmarkLeading: true,
              filled: true,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _config = _config.copyWith(filterLiked: !_config.filterLiked);
                });
              },
            ),
            const SizedBox(height: 8),
            AppCheckRow(
              title: AppStrings.showHidden,
              icon: Icons.visibility_off_outlined,
              isChecked: _config.filterHidden,
              checkmarkLeading: true,
              filled: true,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _config =
                      _config.copyWith(filterHidden: !_config.filterHidden);
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}
