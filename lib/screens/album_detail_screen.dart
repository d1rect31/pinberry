import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../core/share_helper.dart';
import '../core/theme.dart';
import '../models/album_model.dart';
import '../models/pin_model.dart';
import '../providers/albums_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/pins_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/album_editor_dialog.dart';
import '../widgets/app_confirm_dialog.dart';
import '../widgets/pattern_background.dart';
import '../widgets/pin_card.dart';
import '../widgets/ui/app_button.dart';
import '../widgets/ui/app_controls.dart';
import '../widgets/ui/glass_surface.dart';
import 'add_photos_screen.dart';

class AlbumDetailScreen extends ConsumerStatefulWidget {
  final AlbumModel album;

  const AlbumDetailScreen({super.key, required this.album});

  @override
  ConsumerState<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends ConsumerState<AlbumDetailScreen> {
  bool _isSelectionMode = false;
  bool _isLoadingAlbum = false;
  final Set<String> _selectedPinIds = {};

  @override
  void initState() {
    super.initState();
    final needsExpand = widget.album.pinIds.isNotEmpty &&
        widget.album.pins.length < widget.album.pinIds.length;
    if (needsExpand) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshAlbum();
      });
    }
  }

  Future<void> _refreshAlbum() async {
    if (!mounted) return;
    setState(() => _isLoadingAlbum = true);
    try {
      await ref
          .read(albumsProvider.notifier)
          .fetchAlbumById(widget.album.id, forceRefresh: true);
    } finally {
      if (mounted) setState(() => _isLoadingAlbum = false);
    }
  }

  void _enterSelectionMode(String initialPinId) {
    HapticFeedback.mediumImpact();
    setState(() {
      _isSelectionMode = true;
      _selectedPinIds
        ..clear()
        ..add(initialPinId);
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedPinIds.clear();
    });
  }

  void _togglePinSelection(String pinId) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedPinIds.contains(pinId)) {
        _selectedPinIds.remove(pinId);
        if (_selectedPinIds.isEmpty) _isSelectionMode = false;
      } else {
        _selectedPinIds.add(pinId);
      }
    });
  }

  Future<void> _handleBatchRemove(AlbumModel currentAlbum) async {
    if (_selectedPinIds.isEmpty) return;

    final confirmed = await AppConfirmDialog.show(
      context,
      title: AppStrings.removeFromAlbum,
      message: AppStrings.removePinsFromAlbumConfirm(
        _selectedPinIds.length,
        currentAlbum.title,
      ),
      confirmLabel: AppStrings.remove,
      isDestructive: true,
    );

    if (confirmed && mounted) {
      final success = await ref
          .read(albumsProvider.notifier)
          .removePinsFromAlbum(
            albumId: currentAlbum.id,
            pinIds: _selectedPinIds.toList(),
          );

      if (!mounted) return;
      if (success) {
        _exitSelectionMode();
      } else {
        final error = ref.read(albumsProvider).errorMessage;
        if (error != null) AppSnackBar.show(context, error, isError: true);
      }
    }
  }

  Future<void> _handleEditAlbum(AlbumModel currentAlbum) async {
    final result = await AlbumEditorDialog.show(
      context,
      existingAlbum: currentAlbum,
    );

    if (result != null && mounted) {
      final success = await ref.read(albumsProvider.notifier).updateAlbum(
        albumId: currentAlbum.id,
        title: result['title'] ?? currentAlbum.title,
        description: result['description'] ?? currentAlbum.description,
        hidden: result['hidden'] == 'true',
      );

      if (!success && mounted) {
        final error = ref.read(albumsProvider).errorMessage;
        if (error != null) AppSnackBar.show(context, error, isError: true);
      }
    }
  }

  Future<void> _handleDeleteAlbum(AlbumModel currentAlbum) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: AppStrings.deleteAlbum,
      message: AppStrings.deleteAlbumConfirmNamed(currentAlbum.title),
      confirmLabel: AppStrings.delete,
      isDestructive: true,
    );

    if (confirmed && mounted) {
      final success =
          await ref.read(albumsProvider.notifier).deleteAlbum(currentAlbum.id);
      if (!mounted) return;
      if (success) {
        Navigator.of(context).pop();
      } else {
        final error = ref.read(albumsProvider).errorMessage;
        if (error != null) AppSnackBar.show(context, error, isError: true);
      }
    }
  }

  List<PinModel> _resolveAlbumPins(AlbumModel album, List<PinModel> allPins) {
    if (album.pins.isNotEmpty) return album.pins;
    return allPins.where((p) => album.pinIds.contains(p.id)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeState = ref.watch(themeProvider);
    ref.watch(settingsProvider);
    final albumsState = ref.watch(albumsProvider);
    final currentAlbum = albumsState.getAlbum(widget.album.id) ?? widget.album;

    final currentUserId = ref.watch(authProvider).user?.id;
    final isOwner = currentUserId != null && currentUserId == currentAlbum.userId;
    final allPins = ref.watch(pinsProvider).pins;
    final albumPins = _resolveAlbumPins(currentAlbum, allPins);
    final topInset = MediaQuery.paddingOf(context).top + AppDimensions.appBarHeight;

    final secondaryText = AppPalette.textSecondary(isDark);
    final negative = AppPalette.negative(isDark);
    final warning = AppPalette.warning(isDark);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        leading: _isSelectionMode
            ? IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: _exitSelectionMode,
              )
            : IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
        title: Text(
          _isSelectionMode
              ? AppStrings.selectedPinsCount(_selectedPinIds.length)
              : currentAlbum.title,
        ),
        actions: _isSelectionMode
            ? [
                AppButton.ghost(
                  label: _selectedPinIds.length == albumPins.length
                      ? AppStrings.deselectAll
                      : AppStrings.selectAll,
                  size: AppButtonSize.small,
                  onPressed: () {
                    setState(() {
                      if (_selectedPinIds.length == albumPins.length) {
                        _selectedPinIds.clear();
                      } else {
                        _selectedPinIds.addAll(albumPins.map((p) => p.id));
                      }
                    });
                  },
                ),
                IconButton(
                  icon: Icon(Icons.delete_outline_rounded, color: negative, size: 20),
                  tooltip: AppStrings.removeSelectedFromAlbumTooltip,
                  onPressed: _selectedPinIds.isEmpty
                      ? null
                      : () => _handleBatchRemove(currentAlbum),
                ),
              ]
            : [
                IconButton(
                  icon: const Icon(Icons.share_outlined, size: 20),
                  tooltip: AppStrings.shareAlbumTooltip,
                  onPressed: () => ShareHelper.shareAlbum(
                    context: context,
                    album: currentAlbum,
                  ),
                ),
                if (isOwner) ...[
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    tooltip: AppStrings.editAlbumTooltip,
                    onPressed: () => _handleEditAlbum(currentAlbum),
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline_rounded, color: negative, size: 20),
                    tooltip: AppStrings.deleteAlbumTooltip,
                    onPressed: () => _handleDeleteAlbum(currentAlbum),
                  ),
                ],
              ],
      ),
      body: PatternBackground(
        child: RefreshIndicator(
          edgeOffset: topInset,
          color: themeState.primaryColor,
          onRefresh: _refreshAlbum,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
            SliverToBoxAdapter(child: SizedBox(height: topInset + 8)),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (currentAlbum.description.isNotEmpty) ...[
                      Text(
                        currentAlbum.description,
                        style: TextStyle(
                          fontSize: 14,
                          color: secondaryText,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (currentAlbum.hidden) ...[
                      Container(
                        padding: AppDimensions.badgePadding,
                        decoration: BoxDecoration(
                          color: warning.withValues(alpha: 0.14),
                          borderRadius: AppDimensions.badgeBorderRadius,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.visibility_off_outlined,
                              size: 14,
                              color: warning,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              AppStrings.pinHiddenBadge,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: warning,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppStrings.pinsCount(albumPins.length),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: secondaryText,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Row(
                          children: [
                            if (currentUserId != null &&
                                albumPins.isNotEmpty &&
                                !_isSelectionMode)
                              AppButton.ghost(
                                label: AppStrings.select,
                                size: AppButtonSize.small,
                                onPressed: () {
                                  setState(() {
                                    _isSelectionMode = true;
                                    _selectedPinIds.clear();
                                  });
                                },
                              ),
                            if (currentUserId != null && !_isSelectionMode) ...[
                              const SizedBox(width: 8),
                              AppButton.primary(
                                label: AppStrings.addPins,
                                icon: Icons.add_rounded,
                                size: AppButtonSize.small,
                                pill: true,
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => AddPhotosScreen(
                                        albumId: currentAlbum.id,
                                        existingPinIds: currentAlbum.pinIds,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),

            if (_isLoadingAlbum && albumPins.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: themeState.primaryColor,
                    ),
                  ),
                ),
              )
            else if (albumPins.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.photo_library_outlined,
                          size: AppDimensions.iconHero,
                          color: AppPalette.textMuted(isDark),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          AppStrings.noPinsInAlbumYet,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: secondaryText,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (currentUserId != null)
                          AppButton.primary(
                            label: AppStrings.addPins,
                            icon: Icons.add_rounded,
                            pill: true,
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AddPhotosScreen(
                                    albumId: currentAlbum.id,
                                    existingPinIds: currentAlbum.pinIds,
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: AppDimensions.gridFeedPadding,
                sliver: SliverMasonryGrid.count(
                  key: ValueKey(
                    'album_masonry_${albumPins.length}_${albumPins.first.id}',
                  ),
                  crossAxisCount: 2,
                  mainAxisSpacing: AppDimensions.gridFeedSpacing,
                  crossAxisSpacing: AppDimensions.gridFeedSpacing,
                  childCount: albumPins.length,
                  itemBuilder: (context, index) {
                    final pin = albumPins[index];
                    final isSelected = _selectedPinIds.contains(pin.id);

                    if (_isSelectionMode) {
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _togglePinSelection(pin.id),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: AppDimensions.pinBorderRadius,
                              child: Stack(
                                children: [
                                  IgnorePointer(
                                    child: PinCard(
                                      key: ValueKey(pin.id),
                                      pin: pin,
                                      enableHero: false,
                                    ),
                                  ),
                                  if (isSelected)
                                    Positioned.fill(
                                      child: Container(
                                        color: themeState.primaryColor
                                            .withValues(alpha: 0.24),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Positioned.fill(
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: AppDimensions.pinBorderRadius,
                                  onTap: () => _togglePinSelection(pin.id),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: IgnorePointer(
                                child: AppCheckIndicator(
                                  isChecked: isSelected,
                                  size: 24,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return GestureDetector(
                      onLongPress:
                          isOwner ? () => _enterSelectionMode(pin.id) : null,
                      child: PinCard(key: ValueKey(pin.id), pin: pin),
                    );
                  },
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ),
      ),
      ),
    );
  }
}
