import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../core/theme.dart';
import '../models/album_model.dart';
import '../models/pin_model.dart';
import '../providers/albums_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/likes_provider.dart';
import '../providers/pins_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/album_card.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/pattern_background.dart';
import '../widgets/pin_card.dart';
import '../widgets/ui/app_button.dart';
import '../widgets/ui/glass_surface.dart';
import '../widgets/ui/screen_space_gradient.dart';
import 'favourites_screen.dart';
import 'profile_screen.dart';
import 'upload_screen.dart';

class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;

  // Cached combined feed inputs to avoid rebuilding the list on unrelated state updates
  List<PinModel>? _cachedPins;
  List<AlbumModel>? _cachedAlbums;
  String? _cachedQuery;
  FilterConfig? _cachedFilter;
  List<dynamic> _cachedCombinedItems = const [];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 400) {
      ref.read(pinsProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<dynamic> _buildCombinedFeed(
    List<PinModel> pins,
    List<AlbumModel> albums,
    String query,
    FilterConfig config,
  ) {
    if (identical(_cachedPins, pins) &&
        identical(_cachedAlbums, albums) &&
        _cachedQuery == query &&
        _cachedFilter == config) {
      return _cachedCombinedItems;
    }

    final includeAlbums = config.shouldIncludeAlbums && !config.filterLiked;
    final filteredAlbums = includeAlbums
        ? albums.where((a) => config.filterHidden ? a.hidden : !a.hidden).toList()
        : <AlbumModel>[];

    final List<dynamic> result;
    if (query.isNotEmpty || filteredAlbums.isEmpty) {
      result = pins;
    } else if (pins.isEmpty) {
      result = filteredAlbums;
    } else {
      final combined = <dynamic>[];
      int albumIndex = 0;

      for (int i = 0; i < pins.length; i++) {
        if (i > 0 && i % 6 == 0 && albumIndex < filteredAlbums.length) {
          combined.add(filteredAlbums[albumIndex]);
          albumIndex++;
        }
        combined.add(pins[i]);
      }

      while (albumIndex < filteredAlbums.length) {
        combined.add(filteredAlbums[albumIndex]);
        albumIndex++;
      }
      result = combined;
    }

    _cachedPins = pins;
    _cachedAlbums = albums;
    _cachedQuery = query;
    _cachedFilter = config;
    _cachedCombinedItems = result;
    return result;
  }

  Future<void> _openUpload() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const UploadScreen()),
    );
    if (_scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.animateTo(
        0,
        duration: AppMotion.entrance,
        curve: AppMotion.curve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinsState = ref.watch(pinsProvider);
    final albumsState = ref.watch(albumsProvider);
    final likedIds = pinsState.filterConfig.filterLiked
        ? ref.watch(likesProvider.select((s) => s.userLikes))
        : null;
    final authState = ref.watch(authProvider);
    final themeState = ref.watch(themeProvider);
    ref.watch(settingsProvider);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topInset = MediaQuery.paddingOf(context).top + AppDimensions.appBarHeight;
    final primaryText = AppPalette.textPrimary(isDark);
    final secondaryText = AppPalette.textSecondary(isDark);

    return BackdropGroup(
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: GlassAppBar(
          useBackdropGroup: true,
          centerTitle: false,
        titleSpacing: 16,
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: TextStyle(fontSize: 15, color: primaryText),
                decoration: InputDecoration(
                  hintText: AppStrings.searchPinsHint,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: AppDimensions.iconStandard,
                    color: secondaryText,
                  ),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      ref.read(pinsProvider.notifier).clearSearch();
                      setState(() => _isSearching = false);
                    },
                  ),
                ),
                onSubmitted: (val) {
                  ref.read(pinsProvider.notifier).setSearchQuery(val);
                },
              )
            : Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: ScreenSpaceGradientBox(
                        shape: BoxShape.circle,
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: SvgPicture.asset(
                            'assets/images/logo_mono.svg',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      AppStrings.appName,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                        letterSpacing: 0.0,
                      ),
                    ),
                  ],
                ),
              ),
        actions: [
          if (!_isSearching)
            IconButton(
              icon: const Icon(Icons.search_rounded, size: 20),
              tooltip: AppStrings.search,
              onPressed: () => setState(() => _isSearching = true),
            ),
          Consumer(
            builder: (context, ref, _) {
              final hasActiveFilter = ref.watch(
                pinsProvider.select((s) => s.hasActiveFilter),
              );
              return Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: Icon(
                      hasActiveFilter
                          ? Icons.filter_alt_rounded
                          : Icons.filter_alt_outlined,
                      size: 20,
                      color: hasActiveFilter ? themeState.primaryColor : null,
                    ),
                    tooltip: AppStrings.filterFeedTooltip,
                    onPressed: () => FilterSheet.show(context),
                  ),
                  if (hasActiveFilter)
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
              );
            },
          ),
          if (!_isSearching)
            GestureDetector(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
              },
              child: Padding(
                padding: const EdgeInsets.only(right: 12, left: 4),
                child: SizedBox(
                  width: 32,
                  height: 32,
                  child: ScreenSpaceGradientBox(
                    shape: BoxShape.circle,
                    showSpecularHighlight: false,
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: ClipOval(
                        child: Container(
                          color: AppPalette.raised(isDark),
                          alignment: Alignment.center,
                          child: (authState.user != null &&
                                  authState.user!.avatarUrl.isNotEmpty)
                              ? CachedNetworkImage(
                                  imageUrl: authState.user!.avatarUrl,
                                  fit: BoxFit.cover,
                                  width: 28,
                                  height: 28,
                                  errorWidget: (_, _, _) => Text(
                                    authState.user?.displayName.isNotEmpty == true
                                        ? authState.user!.displayName[0].toUpperCase()
                                        : 'U',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: primaryText,
                                    ),
                                  ),
                                )
                              : Text(
                                  authState.user?.displayName.isNotEmpty == true
                                      ? authState.user!.displayName[0].toUpperCase()
                                      : 'U',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: primaryText,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: PatternBackground(
        child: RefreshIndicator(
          edgeOffset: topInset,
          color: themeState.primaryColor,
          onRefresh: () async {
            final isHidden = ref.read(pinsProvider).filterConfig.filterHidden;
            await Future.wait([
              ref.read(pinsProvider.notifier).fetchPins(refresh: true),
              ref
                  .read(albumsProvider.notifier)
                  .fetchAllAlbums(showHidden: isHidden),
            ]);
          },
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(child: SizedBox(height: topInset + 4)),

              // Active Search filter chip
              if (pinsState.searchQuery.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                          decoration: BoxDecoration(
                            color: AppPalette.card(isDark),
                            borderRadius: AppDimensions.chipBorderRadius,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                AppStrings.searchChipLabel(pinsState.searchQuery),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: primaryText,
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () {
                                  _searchController.clear();
                                  ref.read(pinsProvider.notifier).clearSearch();
                                  setState(() => _isSearching = false);
                                },
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Masonry Feed or Loading / Error / Empty
              () {
                final pinsToDisplay = likedIds != null
                    ? pinsState.pins
                        .where((p) => likedIds.containsKey(p.id))
                        .toList()
                    : pinsState.pins;

                final combinedItems = _buildCombinedFeed(
                  pinsToDisplay,
                  albumsState.allAlbums,
                  pinsState.searchQuery,
                  pinsState.filterConfig,
                );

                if (pinsState.isLoading && !pinsState.isRefreshing && combinedItems.isEmpty) {
                  return SliverFillRemaining(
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
                  );
                }

                if (pinsState.errorMessage != null && combinedItems.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.cloud_off_rounded,
                              size: AppDimensions.iconHero,
                              color: AppPalette.textMuted(isDark),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              AppStrings.couldNotLoadFeed,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: primaryText,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              pinsState.errorMessage!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: secondaryText,
                              ),
                            ),
                            const SizedBox(height: 20),
                            AppButton.primary(
                              label: AppStrings.tryAgain,
                              icon: Icons.refresh_rounded,
                              onPressed: () {
                                ref
                                    .read(pinsProvider.notifier)
                                    .fetchPins(refresh: true);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                if (combinedItems.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: themeState.primaryColor
                                    .withValues(alpha: 0.10),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                pinsState.filterConfig.filterLiked
                                    ? Icons.favorite_border_rounded
                                    : Icons.photo_library_outlined,
                                size: AppDimensions.iconHero,
                                color: themeState.primaryColor,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              pinsState.filterConfig.filterLiked
                                  ? AppStrings.noLikedPins
                                  : (pinsState.hasActiveFilter
                                      ? AppStrings.noMatchingMedia
                                      : AppStrings.noPinsYet),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: primaryText,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              pinsState.filterConfig.filterLiked
                                  ? AppStrings.likedPinsFeedHint
                                  : (pinsState.hasActiveFilter
                                      ? AppStrings.adjustFiltersToSeeMore
                                      : AppStrings.beTheFirstToUpload),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: secondaryText,
                              ),
                            ),
                            const SizedBox(height: 24),
                            if (pinsState.hasActiveFilter)
                              AppButton.primary(
                                label: AppStrings.resetFilters,
                                icon: Icons.refresh_rounded,
                                onPressed: () => ref
                                    .read(pinsProvider.notifier)
                                    .resetFilters(),
                              )
                            else
                              AppButton.primary(
                                label: AppStrings.uploadPin,
                                icon: Icons.add_photo_alternate_outlined,
                                onPressed: _openUpload,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return SliverPadding(
                  key: ValueKey(
                    'feed_padding_${pinsState.feedVersion}_${pinsState.searchQuery}',
                  ),
                  padding: AppDimensions.gridFeedPadding,
                  sliver: SliverMasonryGrid.count(
                    key: ValueKey(
                      'feed_masonry_${pinsState.feedVersion}_${pinsState.searchQuery}',
                    ),
                    crossAxisCount: 2,
                    mainAxisSpacing: AppDimensions.gridFeedSpacing,
                    crossAxisSpacing: AppDimensions.gridFeedSpacing,
                    childCount: combinedItems.length,
                    itemBuilder: (context, index) {
                      final item = combinedItems[index];
                      if (item is AlbumModel) {
                        return AlbumCard(
                          key: ValueKey('album_${item.id}'),
                          album: item,
                        );
                      } else if (item is PinModel) {
                        return PinCard(key: ValueKey(item.id), pin: item);
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                );
              }(),

              if (pinsState.isLoadingMore)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            themeState.primaryColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 96)),
            ],
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Left: Quiet frosted Favourites glass button
            GestureDetector(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FavouritesScreen()),
                );
              },
              child: SizedBox(
                width: 48,
                height: 48,
                child: GlassSurface(
                  borderRadius: BorderRadius.circular(16),
                  borderStyle: GlassBorderStyle.gradient,
                  blurSigma: 12,
                  showShadow: true,
                  useBackdropGroup: true,
                  child: Icon(
                    Icons.favorite_outline_rounded,
                    color: primaryText,
                    size: 20,
                  ),
                ),
              ),
            ),

            // Right: Tactile screen-space OKLAB gradient + Create pill (zero glow)
            AppButton.primary(
              label: AppStrings.create,
              icon: Icons.add_rounded,
              size: AppButtonSize.large,
              pill: true,
              onPressed: _openUpload,
            ),
          ],
        ),
      ),
      ),
    );
  }
}
