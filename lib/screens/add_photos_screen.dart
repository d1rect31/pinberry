import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/pocketbase_client.dart';
import '../core/theme.dart';
import '../models/pin_model.dart';
import '../providers/albums_provider.dart';
import '../providers/likes_provider.dart';
import '../providers/pins_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/pattern_background.dart';
import '../widgets/pin_card.dart';
import '../widgets/ui/app_button.dart';
import '../widgets/ui/app_controls.dart';
import '../widgets/ui/glass_surface.dart';

class AddPhotosScreen extends ConsumerStatefulWidget {
  final String albumId;
  final List<String> existingPinIds;

  const AddPhotosScreen({
    super.key,
    required this.albumId,
    required this.existingPinIds,
  });

  @override
  ConsumerState<AddPhotosScreen> createState() => _AddPhotosScreenState();
}

class _AddPhotosScreenState extends ConsumerState<AddPhotosScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selectedPinIds = {};
  String _searchQuery = '';
  FilterConfig _filterConfig = const FilterConfig();
  List<PinModel>? _loadedPins;
  bool _isLoadingPins = true;
  bool _isAdding = false;

  @override
  void initState() {
    super.initState();
    _fetchPins();
  }

  Future<void> _fetchPins() async {
    setState(() => _isLoadingPins = true);

    try {
      final records = await PocketBaseService.instance.executeWithAutoFailover(
        (pb) => pb.collection(AppConstants.pinsCollection).getFullList(
          sort: '-created',
          expand: 'user',
        ),
      );
      final pins = records.map((r) => PinModel.fromRecord(r)).toList();
      if (mounted) {
        setState(() {
          _loadedPins = pins;
          _isLoadingPins = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingPins = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<PinModel> _getAvailablePins(
    List<PinModel> allPins,
    LikesState likesState,
  ) {
    var available =
        allPins.where((p) => !widget.existingPinIds.contains(p.id)).toList();

    if (_filterConfig.filterLiked) {
      available = available.where((p) => likesState.isPinLiked(p.id)).toList();
    }
    if (_filterConfig.filterHidden) {
      available = available.where((p) => p.hidden).toList();
    }

    final incPhotos = _filterConfig.shouldIncludePhotos;
    final incVideos = _filterConfig.shouldIncludeVideos;
    if (incPhotos && !incVideos) {
      available = available.where((p) => !p.isVideo).toList();
    } else if (incVideos && !incPhotos) {
      available = available.where((p) => p.isVideo).toList();
    }

    if (_filterConfig.sortOrder == PinSortOrder.newest) {
      available.sort((a, b) => b.created.compareTo(a.created));
    } else if (_filterConfig.sortOrder == PinSortOrder.oldest) {
      available.sort((a, b) => a.created.compareTo(b.created));
    }

    if (_searchQuery.trim().isEmpty) return available;
    final q = _searchQuery.toLowerCase().trim();
    return available.where((p) {
      return p.title.toLowerCase().contains(q) ||
          p.description.toLowerCase().contains(q) ||
          p.tags.toLowerCase().contains(q);
    }).toList();
  }

  void _togglePinSelection(String pinId) {
    if (_selectedPinIds.contains(pinId)) {
      HapticFeedback.selectionClick();
      setState(() => _selectedPinIds.remove(pinId));
      return;
    }

    final currentAlbum = ref.read(albumsProvider).getAlbum(widget.albumId);
    final currentPinsCount =
        currentAlbum?.pinIds.length ?? widget.existingPinIds.length;
    final remainingCapacity = AppConstants.maxAlbumPinsCount - currentPinsCount;

    if (_selectedPinIds.length >= remainingCapacity) {
      HapticFeedback.heavyImpact();
      AppSnackBar.show(context, AppStrings.albumLimitReached, isError: true);
      return;
    }

    HapticFeedback.selectionClick();
    setState(() => _selectedPinIds.add(pinId));
  }

  Future<void> _handleAddSelected() async {
    if (_selectedPinIds.isEmpty || _isAdding) return;

    setState(() => _isAdding = true);

    final success = await ref.read(albumsProvider.notifier).addPinsToAlbum(
      albumId: widget.albumId,
      pinIds: _selectedPinIds.toList(),
    );

    if (!mounted) return;
    setState(() => _isAdding = false);
    if (success) {
      Navigator.of(context).pop();
    } else {
      final error = ref.read(albumsProvider).errorMessage;
      if (error != null) AppSnackBar.show(context, error, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeState = ref.watch(themeProvider);
    final likesState = ref.watch(likesProvider);
    final allPins = _loadedPins ?? const <PinModel>[];
    final availablePins = _getAvailablePins(allPins, likesState);
    final topInset = MediaQuery.paddingOf(context).top + AppDimensions.appBarHeight;

    final primaryText = AppPalette.textPrimary(isDark);
    final secondaryText = AppPalette.textSecondary(isDark);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(AppStrings.selectPins),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: Icon(
                  _filterConfig.hasActiveFilter
                      ? Icons.filter_alt_rounded
                      : Icons.filter_alt_outlined,
                  size: 20,
                  color: _filterConfig.hasActiveFilter
                      ? themeState.primaryColor
                      : null,
                ),
                tooltip: AppStrings.filter,
                onPressed: () async {
                  final result = await FilterSheet.show(
                    context,
                    initialConfig: _filterConfig,
                    showAlbumsOption: false,
                  );
                  if (result != null && mounted) {
                    setState(() => _filterConfig = result);
                  }
                },
              ),
              if (_filterConfig.hasActiveFilter)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: themeState.primaryColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppPalette.surface(isDark),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (_selectedPinIds.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: AppButton.ghost(
                label: AppStrings.addCount(_selectedPinIds.length),
                size: AppButtonSize.small,
                isLoading: _isAdding,
                onPressed: _isAdding ? null : _handleAddSelected,
              ),
            ),
        ],
      ),
      body: PatternBackground(
        child: RefreshIndicator(
          edgeOffset: topInset,
          color: themeState.primaryColor,
          onRefresh: _fetchPins,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(child: SizedBox(height: topInset + 8)),

              // Search bar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: TextField(
                    controller: _searchController,
                    style: TextStyle(fontSize: 14, color: primaryText),
                    decoration: InputDecoration(
                      hintText: AppStrings.searchPinsHint,
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: AppDimensions.iconStandard,
                        color: secondaryText,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: Icon(
                                Icons.clear_rounded,
                                size: AppDimensions.iconStandard,
                                color: secondaryText,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val),
                  ),
                ),
              ),

              if (_isLoadingPins && _loadedPins == null)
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
              else if (availablePins.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _filterConfig.filterLiked
                                ? Icons.favorite_border_rounded
                                : Icons.photo_library_outlined,
                            size: AppDimensions.iconHero,
                            color: AppPalette.textMuted(isDark),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _searchQuery.isNotEmpty
                                ? AppStrings.noMatchingPins
                                : (_filterConfig.filterLiked
                                    ? AppStrings.noLikedPinsShort
                                    : (_filterConfig.hasActiveFilter
                                        ? AppStrings.noPins
                                        : AppStrings.allPinsInAlbum)),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: secondaryText, fontSize: 14),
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
                      'add_photos_masonry_${availablePins.length}_${availablePins.first.id}',
                    ),
                    crossAxisCount: 2,
                    mainAxisSpacing: AppDimensions.gridFeedSpacing,
                    crossAxisSpacing: AppDimensions.gridFeedSpacing,
                    childCount: availablePins.length,
                    itemBuilder: (context, index) {
                      final pin = availablePins[index];
                      final isSelected = _selectedPinIds.contains(pin.id);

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
                    },
                  ),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 96)),
            ],
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _selectedPinIds.isEmpty
          ? null
          : AppButton.primary(
              label: _isAdding
                  ? AppStrings.adding
                  : AppStrings.addPinsCount(_selectedPinIds.length),
              icon: Icons.add_rounded,
              size: AppButtonSize.large,
              pill: true,
              isLoading: _isAdding,
              onPressed: _isAdding ? null : _handleAddSelected,
            ),
    );
  }
}
