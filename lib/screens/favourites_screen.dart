import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../core/theme.dart';
import '../providers/albums_provider.dart';
import '../providers/likes_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/album_card.dart';
import '../widgets/album_editor_dialog.dart';
import '../widgets/pattern_background.dart';
import '../widgets/pin_card.dart';
import '../widgets/ui/app_button.dart';
import '../widgets/ui/app_controls.dart';
import '../widgets/ui/glass_surface.dart';
import 'album_detail_screen.dart';

class FavouritesScreen extends ConsumerStatefulWidget {
  const FavouritesScreen({super.key});

  @override
  ConsumerState<FavouritesScreen> createState() => _FavouritesScreenState();
}

class _FavouritesScreenState extends ConsumerState<FavouritesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(albumsProvider.notifier).fetchUserAlbums();
      ref.read(likesProvider.notifier).loadUserLikes();
    });
  }

  Future<void> _refresh() {
    return Future.wait([
      ref.read(albumsProvider.notifier).fetchUserAlbums(),
      ref.read(likesProvider.notifier).loadUserLikes(forceRefresh: true),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final albumsState = ref.watch(albumsProvider);
    final likesState = ref.watch(likesProvider);
    final primaryColor = ref.watch(themeProvider.select((s) => s.primaryColor));
    final topInset = MediaQuery.paddingOf(context).top + AppDimensions.appBarHeight;

    final likedPins = likesState.likedPins;
    final albums = albumsState.userAlbums;
    final showLikesLoading =
        (!likesState.hasLoadedLikedPins && likesState.isLoadingLikedPins) ||
            (likesState.isLoadingLikedPins && likedPins.isEmpty);

    final primaryText = AppPalette.textPrimary(isDark);
    final secondaryText = AppPalette.textSecondary(isDark);
    final negative = AppPalette.negative(isDark);

    return BackdropGroup(
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: GlassAppBar(
          useBackdropGroup: true,
          title: Text(AppStrings.favourites),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: PatternBackground(
          child: RefreshIndicator(
            edgeOffset: topInset,
            color: primaryColor,
            onRefresh: _refresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(child: SizedBox(height: topInset + 8)),

                // Section 1: Collections / Albums Header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppStrings.collections,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: primaryText,
                          ),
                        ),
                        AppButton.ghost(
                          label: AppStrings.newAlbum,
                          icon: Icons.add_rounded,
                          size: AppButtonSize.small,
                          onPressed: () async {
                            final nav = Navigator.of(context);
                            final result = await AlbumEditorDialog.show(context);
                            if (result != null && mounted) {
                              final newAlbum = await ref
                                  .read(albumsProvider.notifier)
                                  .createAlbum(
                                    title: result['title']!,
                                    description: result['description'] ?? '',
                                    hidden: result['hidden'] == 'true',
                                  );
                              if (newAlbum != null && mounted) {
                                nav.push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AlbumDetailScreen(album: newAlbum),
                                  ),
                                );
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                // Section 1: Collections Horizontal List
                SliverToBoxAdapter(
                  child: albumsState.isLoading && albums.isEmpty
                      ? AppSectionCard(
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          child: const SizedBox(
                            height: 140,
                            child: Center(
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                          ),
                        )
                      : albums.isEmpty
                          ? AppSectionCard(
                              margin: const EdgeInsets.symmetric(horizontal: 16),
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.collections_outlined,
                                    size: 28,
                                    color: AppPalette.textMuted(isDark),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppStrings.noCollectionsYet,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: primaryText,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          AppStrings.createAlbumsPrompt,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: secondaryText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : SizedBox(
                              height: 140,
                              child: ListView.separated(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                itemCount: albums.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (context, index) {
                                  return SizedBox(
                                    width: 140,
                                    height: 140,
                                    child: AlbumCard(album: albums[index]),
                                  );
                                },
                              ),
                            ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 24)),

                // Section 2: Likes Header
                SliverToBoxAdapter(
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        Icon(
                          Icons.favorite_rounded,
                          color: negative,
                          size: AppDimensions.iconStandard,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppStrings.likes,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: primaryText,
                          ),
                        ),
                        if (likedPins.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            '${likedPins.length}',
                            style: TextStyle(
                              color: AppPalette.textMuted(isDark),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // Section 2: Likes Masonry Grid (single-source likedPinsProvider)
                if (showLikesLoading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ),
                  )
                else if (likedPins.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.favorite_border_rounded,
                              size: AppDimensions.iconHero,
                              color: AppPalette.textMuted(isDark),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              AppStrings.noLikedPinsYet,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: primaryText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppStrings.likePinsPrompt,
                              textAlign: TextAlign.center,
                              style:
                                  TextStyle(color: secondaryText, fontSize: 13),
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
                        'fav_masonry_${likedPins.length}_${likedPins.first.id}',
                      ),
                      crossAxisCount: 2,
                      mainAxisSpacing: AppDimensions.gridFeedSpacing,
                      crossAxisSpacing: AppDimensions.gridFeedSpacing,
                      childCount: likedPins.length,
                      itemBuilder: (context, index) {
                        final pin = likedPins[index];
                        return PinCard(key: ValueKey(pin.id), pin: pin);
                      },
                    ),
                  ),

                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
