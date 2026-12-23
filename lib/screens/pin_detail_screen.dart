import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../core/image_memory_cache.dart';
import '../core/pocketbase_client.dart';
import '../core/share_helper.dart';
import '../core/theme.dart';
import '../core/video_disk_cache.dart';
import '../models/comment_model.dart';
import '../models/pin_model.dart';
import '../providers/albums_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/comments_provider.dart';
import '../providers/likes_provider.dart';
import '../providers/pins_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/theme_provider.dart';
import '../services/pin_navigation_controller.dart';
import '../services/recommendation_service.dart';
import '../widgets/app_confirm_dialog.dart';
import '../widgets/edit_pin_sheet.dart';
import '../widgets/fullscreen_image_viewer.dart';
import '../widgets/pin_card.dart';
import '../widgets/pin_image.dart';
import '../widgets/pin_video_player.dart';
import '../widgets/save_to_album_sheet.dart';
import '../widgets/smart_pin_route.dart';
import '../widgets/ui/app_button.dart';
import '../widgets/ui/app_controls.dart';
import '../widgets/ui/glass_surface.dart';
import '../widgets/ui/screen_space_gradient.dart';

class PinDetailScreen extends ConsumerStatefulWidget {
  final PinModel pin;
  final String? heroTag;
  final bool enableHero;
  final SmartPinPageRoute<dynamic>? smartRoute;
  final int trailDepth;

  const PinDetailScreen({
    super.key,
    required this.pin,
    this.heroTag,
    this.enableHero = true,
    this.smartRoute,
    this.trailDepth = 1,
  });

  @override
  ConsumerState<PinDetailScreen> createState() => _PinDetailScreenState();
}

class _PinDetailScreenState extends ConsumerState<PinDetailScreen> {
  late PinModel _currentPin;
  bool _isDownloading = false;
  bool _isDeleting = false;
  bool _showZoomHint = false;
  bool _areTagsExpanded = false;
  bool _transitionSettled = false;
  Timer? _zoomHintTimer;
  Animation<double>? _routeAnim;
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _commentFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _heroMediaKey = GlobalKey();
  List<PinModel> _relatedPins = const [];
  bool _isLoadingRelated = true;

  @override
  void initState() {
    super.initState();
    _currentPin = widget.pin;
    _scrollController.addListener(_onScrollForHeroGate);
    _zoomHintTimer = Timer(const Duration(milliseconds: 380), () {
      if (mounted) {
        setState(() => _showZoomHint = true);
      }
    });

    final anim = widget.smartRoute?.animation;
    if (anim == null ||
        anim.status == AnimationStatus.completed ||
        !widget.enableHero) {
      _transitionSettled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _startDeferredFetches();
        _onScrollForHeroGate();
      });
    } else {
      _routeAnim = anim;
      anim.addStatusListener(_onRouteStatusChanged);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onScrollForHeroGate();
      });
    }
  }

  void _onRouteStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_transitionSettled) {
      _routeAnim?.removeStatusListener(_onRouteStatusChanged);
      _routeAnim = null;
      if (!mounted) return;
      setState(() => _transitionSettled = true);
      _startDeferredFetches();
    }
  }

  void _startDeferredFetches() {
    if (!mounted) return;
    ref.read(likesProvider.notifier).fetchPinLikeCount(_currentPin.id);
    ref.read(commentsProvider.notifier).fetchComments(_currentPin.id);
    _loadRelatedPins();
  }

  void _onScrollForHeroGate() {
    if (!mounted || widget.smartRoute == null || !_scrollController.hasClients) {
      return;
    }
    widget.smartRoute!.updateHeroGate(
      detailScrollOffset: _scrollController.offset,
      detailMediaKey: _heroMediaKey,
      viewportSize: MediaQuery.sizeOf(context),
    );
  }

  @override
  void didUpdateWidget(covariant PinDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pin.id != widget.pin.id) {
      setState(() {
        _currentPin = widget.pin;
        _isLoadingRelated = true;
      });
      _loadRelatedPins();
    }
  }

  Future<void> _loadRelatedPins() async {
    final cachedPins = ref.read(pinsProvider).pins;
    final albums = ref.read(albumsProvider).allAlbums;
    final sameAlbumPinIds = <String>{};
    for (final album in albums) {
      if (album.pinIds.contains(_currentPin.id)) {
        sameAlbumPinIds.addAll(album.pinIds);
      }
    }
    sameAlbumPinIds.remove(_currentPin.id);

    final related = await RecommendationService.fetchRelatedPins(
      currentPin: _currentPin,
      cachedPins: cachedPins,
      sameAlbumPinIds: sameAlbumPinIds,
      limit: 12,
    );

    if (mounted) {
      setState(() {
        _relatedPins = related;
        _isLoadingRelated = false;
      });
    }
  }

  Future<void> _handleEdit() async {
    final updatedPin = await EditPinSheet.show(context, pin: _currentPin);
    if (updatedPin != null && mounted) {
      setState(() => _currentPin = updatedPin);
      _loadRelatedPins();
    }
  }

  void _handleSaveToAlbum() {
    SaveToAlbumSheet.show(context, pin: _currentPin);
  }

  @override
  void dispose() {
    _zoomHintTimer?.cancel();
    _routeAnim?.removeStatusListener(_onRouteStatusChanged);
    _scrollController.removeListener(_onScrollForHeroGate);
    _scrollController.dispose();
    _commentController.dispose();
    _commentFocusNode.dispose();
    super.dispose();
  }

  void _openFullscreenViewer() {
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.transparent,
        pageBuilder: (context, animation, secondaryAnimation) =>
            FullscreenImageViewer(pin: _currentPin),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            GlassTransitionScope(animation: animation, child: child),
      ),
    );
  }

  Future<void> _saveToGallery() async {
    final pin = _currentPin;
    if (kIsWeb) {
      Clipboard.setData(ClipboardData(text: pin.shareUrl));
      AppSnackBar.show(context, AppStrings.shareLinkCopiedWeb);
      return;
    }

    setState(() => _isDownloading = true);

    try {
      final hasAccess = await Gal.hasAccess();
      if (!hasAccess) {
        final granted = await Gal.requestAccess();
        if (!granted) {
          if (mounted) {
            AppSnackBar.show(
              context,
              AppStrings.galleryPermissionRequired,
              isError: true,
            );
          }
          return;
        }
      }

      final token = PocketBaseService.instance.pb.authStore.token;
      final authHeaders = token.isNotEmpty
          ? <String, String>{'Authorization': 'Bearer $token'}
          : const <String, String>{};

      if (pin.isVideo) {
        final cachedFile = await VideoDiskCache.instance.getCachedFile(
          pin.id,
          pin.video,
        );
        String filePath;
        if (cachedFile != null) {
          filePath = cachedFile.path;
        } else {
          final downloadUrl = pin.videoUrl;
          if (downloadUrl.isEmpty) {
            throw Exception('Video URL is empty');
          }
          final response = await http.get(
            Uri.parse(downloadUrl),
            headers: authHeaders,
          );
          if (response.statusCode != 200) {
            throw Exception(
              'Failed to download video (HTTP ${response.statusCode})',
            );
          }
          final tempDir = await getTemporaryDirectory();
          filePath = '${tempDir.path}/pinberry_${pin.id}.mp4';
          await File(filePath).writeAsBytes(response.bodyBytes);
        }

        await Gal.putVideo(filePath);
        if (mounted) {
          AppSnackBar.show(context, AppStrings.videoSavedSuccess, isSuccess: true);
        }
      } else {
        final tempDir = await getTemporaryDirectory();
        final filePath = '${tempDir.path}/pinberry_${pin.id}.jpg';
        final file = File(filePath);

        final cachedBytes = ImageMemoryCache.instance.get(pin.originalUrl);
        if (cachedBytes != null && cachedBytes.isNotEmpty) {
          await file.writeAsBytes(cachedBytes);
        } else {
          final response = await http.get(
            Uri.parse(pin.originalUrl),
            headers: authHeaders,
          );
          if (response.statusCode != 200) {
            throw Exception(
              'Failed to download image (HTTP ${response.statusCode})',
            );
          }
          await file.writeAsBytes(response.bodyBytes);
        }

        await Gal.putImage(filePath);
        if (mounted) {
          AppSnackBar.show(context, AppStrings.photoSavedSuccess, isSuccess: true);
        }
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppStrings.saveFailedWithReason(e.toString()),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  Future<void> _handleDelete() async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: AppStrings.deletePinConfirmTitle,
      message: AppStrings.deletePinConfirmMessage,
      confirmLabel: AppStrings.delete,
      isDestructive: true,
    );

    if (confirmed && mounted) {
      setState(() => _isDeleting = true);
      final success = await ref
          .read(pinsProvider.notifier)
          .deletePin(_currentPin.id);
      if (!mounted) return;
      setState(() => _isDeleting = false);

      if (success) {
        Navigator.of(context).pop();
        AppSnackBar.show(context, AppStrings.pinDeletedSuccess, isSuccess: true);
      } else {
        AppSnackBar.show(context, AppStrings.pinDeleteFailed, isError: true);
      }
    }
  }

  Future<void> _sharePin() async {
    await ShareHelper.sharePin(context: context, pin: _currentPin);
  }

  @override
  Widget build(BuildContext context) {
    final pin = _currentPin;
    final authState = ref.watch(authProvider);
    final themeState = ref.watch(themeProvider);
    final likesState = ref.watch(likesProvider);
    final isLiked = likesState.isPinLiked(pin.id);
    final likeCount = likesState.getLikeCount(pin.id);

    final currentUserId = authState.user?.id;
    final isOwner = currentUserId != null && currentUserId == pin.userId;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppPalette.textPrimary(isDark);
    final secondaryText = AppPalette.textSecondary(isDark);
    final negative = AppPalette.negative(isDark);
    final warning = AppPalette.warning(isDark);
    final topPadding = MediaQuery.paddingOf(context).top;
    final routeAnim = GlassTransitionScope.maybeOf(context);

    Widget compactPillAction({
      required Widget icon,
      required String tooltip,
      required VoidCallback? onPressed,
      Color? tintColor,
    }) {
      return Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: Container(
              width: 34,
              height: 34,
              decoration: tintColor != null
                  ? BoxDecoration(color: tintColor, shape: BoxShape.circle)
                  : null,
              alignment: Alignment.center,
              child: icon,
            ),
          ),
        ),
      );
    }

    Widget fadeBelowHero(Widget child) {
      if (widget.enableHero && routeAnim != null) {
        return FadeTransition(opacity: routeAnim, child: child);
      }
      return child;
    }

    final mediaWidget = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: pin.isVideo
          ? PinVideoPlayer(
              pin: pin,
              autoPlay: true,
              looping: true,
              borderRadius: AppDimensions.cardBorderRadius,
            )
          : GestureDetector(
              onTap: _openFullscreenViewer,
              child: ClipRRect(
                borderRadius: AppDimensions.cardBorderRadius,
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    if (widget.enableHero)
                      KeyedSubtree(
                        key: _heroMediaKey,
                        child: widget.smartRoute != null
                            ? ValueListenableBuilder<bool>(
                                valueListenable:
                                    widget.smartRoute!.canHeroReturn,
                                builder: (_, heroEnabled, child) => HeroMode(
                                  enabled: heroEnabled,
                                  child: child!,
                                ),
                                child: Hero(
                                  tag: widget.heroTag ?? 'hero-pin-${pin.id}',
                                  flightShuttleBuilder: (
                                    flightContext,
                                    animation,
                                    direction,
                                    fromHeroContext,
                                    toHeroContext,
                                  ) =>
                                      buildPinHeroShuttle(
                                    pin: pin,
                                    animation: animation,
                                    toHeroContext: toHeroContext,
                                  ),
                                  child: PinImage(
                                    pin: pin,
                                    isThumbnail: false,
                                    deferHighRes: !_transitionSettled,
                                    fit: BoxFit.fitWidth,
                                    width: double.infinity,
                                  ),
                                ),
                              )
                            : Hero(
                                tag: widget.heroTag ?? 'hero-pin-${pin.id}',
                                flightShuttleBuilder: (
                                  flightContext,
                                  animation,
                                  direction,
                                  fromHeroContext,
                                  toHeroContext,
                                ) =>
                                    buildPinHeroShuttle(
                                  pin: pin,
                                  animation: animation,
                                  toHeroContext: toHeroContext,
                                ),
                                child: PinImage(
                                  pin: pin,
                                  isThumbnail: false,
                                  deferHighRes: !_transitionSettled,
                                  fit: BoxFit.fitWidth,
                                  width: double.infinity,
                                ),
                              ),
                      )
                    else
                      KeyedSubtree(
                        key: _heroMediaKey,
                        child: PinImage(
                          pin: pin,
                          isThumbnail: false,
                          deferHighRes: !_transitionSettled,
                          fit: BoxFit.fitWidth,
                          width: double.infinity,
                        ),
                      ),
                    Positioned(
                      bottom: 12,
                      right: 12,
                      child: AnimatedOpacity(
                        opacity: _showZoomHint ? 1.0 : 0.0,
                        duration: AppMotion.entrance,
                        curve: AppMotion.curve,
                        child: AnimatedSlide(
                          offset: _showZoomHint
                              ? Offset.zero
                              : const Offset(0, 0.2),
                          duration: AppMotion.entrance,
                          curve: AppMotion.curve,
                          child: Material(
                            type: MaterialType.transparency,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.62),
                                borderRadius: AppDimensions.chipBorderRadius,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.zoom_in_rounded,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    AppStrings.tapToZoom,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w500,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );

    final scrollView = CustomScrollView(
      controller: _scrollController,
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: SizedBox(height: topPadding + AppDimensions.appBarHeight + 8),
        ),
        SliverToBoxAdapter(child: mediaWidget),
        SliverToBoxAdapter(
          child: fadeBelowHero(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Action Toolbar
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Row(
                    children: [
                      _buildLikeActionButton(isLiked, likeCount, isDark),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AppButton.primary(
                          label: _isDownloading
                              ? AppStrings.saving
                              : (pin.isVideo
                                  ? AppStrings.saveVideoToGallery
                                  : AppStrings.saveToGallery),
                          icon: Icons.download_rounded,
                          size: AppButtonSize.large,
                          pill: true,
                          isLoading: _isDownloading,
                          expanded: true,
                          onPressed: _isDownloading ? null : _saveToGallery,
                        ),
                      ),
                    ],
                  ),
                ),

                // Pin Metadata Card
                AppSectionCard(
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  padding: AppDimensions.cardPaddingLarge,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  if (pin.hidden) ...[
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

                  if (pin.title.isNotEmpty) ...[
                    Text(
                      pin.title,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                  if (pin.description.isNotEmpty) ...[
                    Text(
                      pin.description,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: secondaryText,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (pin.tagsList.isNotEmpty) ...[
                    Builder(
                      builder: (context) {
                        final allTags = pin.tagsList;
                        final showTruncated =
                            allTags.length > 6 && !_areTagsExpanded;
                        final displayTags = showTruncated
                            ? allTags.take(6).toList()
                            : allTags;

                        return Wrap(
                          spacing: AppDimensions.tagSpacing,
                          runSpacing: AppDimensions.tagRunSpacing,
                          children: [
                            ...displayTags.map(
                              (tag) => AppTagChip(
                                label: tag,
                                onTap: () {
                                  ref
                                      .read(pinsProvider.notifier)
                                      .setSearchQuery(tag);
                                  Navigator.of(context).pop();
                                },
                              ),
                            ),
                            if (showTruncated)
                              AppTagChip(
                                label: '+${allTags.length - 6}',
                                showHash: false,
                                onTap: () =>
                                    setState(() => _areTagsExpanded = true),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                  ],

                  if (pin.title.isNotEmpty ||
                      pin.description.isNotEmpty ||
                      pin.tagsList.isNotEmpty) ...[
                    const Divider(height: 1),
                    const SizedBox(height: 16),
                  ],

                  // Author info
                  Row(
                    children: [
                      if (pin.author?.avatarUrl.isNotEmpty == true)
                        ClipOval(
                          child: CachedNetworkImage(
                            imageUrl: pin.author!.avatarUrl,
                            width: 36,
                            height: 36,
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) =>
                                const Icon(Icons.person_outline_rounded, size: 18),
                          ),
                        )
                      else
                        CircleAvatar(
                          radius: 18,
                          backgroundColor:
                              themeState.primaryColor.withValues(alpha: 0.14),
                          child: Text(
                            pin.author?.displayName.isNotEmpty == true
                                ? pin.author!.displayName[0].toUpperCase()
                                : 'U',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: themeState.primaryColor,
                            ),
                          ),
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              pin.author?.displayName ??
                                  AppStrings.anonymousUser,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: primaryText,
                              ),
                            ),
                            Text(
                              AppStrings.uploadedAt(pin.formattedDateTime),
                              style: TextStyle(
                                fontSize: 12,
                                color: AppPalette.textMuted(isDark),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Comments Card
            _buildCommentsSection(
              context,
              isDark,
              themeState,
              currentUserId,
              isOwner,
            ),

            const SizedBox(height: 16),
              ],
            ),
          ),
        ),

        // Lazy Related Pins ("More like this")
        if (_isLoadingRelated || _relatedPins.isNotEmpty)
          SliverToBoxAdapter(
            child: fadeBelowHero(
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Text(
                  AppStrings.moreLikeThis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppPalette.textPrimary(isDark),
                  ),
                ),
              ),
            ),
          ),
        if (_isLoadingRelated && _relatedPins.isEmpty && _transitionSettled)
          SliverToBoxAdapter(
            child: fadeBelowHero(
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            ),
          )
        else if (_relatedPins.isNotEmpty)
          SliverPadding(
            padding: AppDimensions.gridFeedPadding,
            sliver: SliverMasonryGrid.count(
              crossAxisCount: 2,
              mainAxisSpacing: AppDimensions.gridFeedSpacing,
              crossAxisSpacing: AppDimensions.gridFeedSpacing,
              childCount: _relatedPins.length,
              itemBuilder: (context, index) {
                final relatedPin = _relatedPins[index];
                return PinCard(
                  key: ValueKey('related-${relatedPin.id}'),
                  pin: relatedPin,
                  enableHero: true,
                );
              },
            ),
          ),

        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );

    final scaffold = (widget.enableHero && routeAnim != null)
        ? AnimatedBuilder(
            animation: routeAnim,
            builder: (context, child) => Scaffold(
              backgroundColor: AppPalette.background(isDark)
                  .withValues(alpha: routeAnim.value.clamp(0.0, 1.0)),
              body: child,
            ),
            child: scrollView,
          )
        : Scaffold(
            backgroundColor: AppPalette.background(isDark),
            body: scrollView,
          );

    final topOverlay = Positioned(
      top: topPadding + 8,
      left: 12,
      right: 12,
      child: Row(
        children: [
          // Depth-aware top-left button: ← at depth 1, Return-to-Feed ⊞ at depth >= 2
          GlassIconButton(
            useBackdropGroup: true,
            showShadow: true,
            tooltip: widget.trailDepth >= 2
                ? AppStrings.backToFeed
                : MaterialLocalizations.of(context).backButtonTooltip,
            icon: AnimatedSwitcher(
              duration: AppMotion.fast,
              switchInCurve: AppMotion.curve,
              switchOutCurve: AppMotion.curve,
              transitionBuilder: (child, anim) => ScaleTransition(
                scale: anim,
                child: FadeTransition(opacity: anim, child: child),
              ),
              child: Icon(
                widget.trailDepth >= 2
                    ? Icons.grid_view_rounded
                    : Icons.arrow_back_rounded,
                key: ValueKey<bool>(widget.trailDepth >= 2),
                size: AppDimensions.iconStandard,
                color: primaryText,
              ),
            ),
            onPressed: () {
              if (widget.trailDepth >= 2) {
                PinNavigationController.instance.popToOrigin(context);
              } else {
                Navigator.of(context).maybePop();
              }
            },
          ),
          const Spacer(),
          // Single shared GlassActionPill collapses up to 6 blur passes into 1
          GlassActionPill(
            useBackdropGroup: true,
            showShadow: true,
            children: [
              compactPillAction(
                tooltip: isLiked
                    ? AppStrings.unlikePinTooltip
                    : AppStrings.likePinTooltip,
                tintColor: isLiked ? negative.withValues(alpha: 0.20) : null,
                icon: Icon(
                  isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: AppDimensions.iconStandard,
                  color: isLiked ? negative : primaryText,
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ref
                      .read(likesProvider.notifier)
                      .toggleLike(pin.id, pin: _currentPin);
                },
              ),
              compactPillAction(
                tooltip: AppStrings.saveToCollectionTooltip,
                icon: Icon(
                  Icons.bookmark_add_outlined,
                  size: AppDimensions.iconStandard,
                  color: primaryText,
                ),
                onPressed: _handleSaveToAlbum,
              ),
              compactPillAction(
                tooltip: AppStrings.sharePinTooltip,
                icon: Icon(
                  Icons.share_outlined,
                  size: AppDimensions.iconStandard,
                  color: primaryText,
                ),
                onPressed: _sharePin,
              ),
              if (isOwner) ...[
                compactPillAction(
                  tooltip:
                      pin.hidden ? AppStrings.unhidePin : AppStrings.hidePin,
                  tintColor:
                      pin.hidden ? warning.withValues(alpha: 0.20) : null,
                  icon: Icon(
                    pin.hidden
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: AppDimensions.iconStandard,
                    color: pin.hidden ? warning : primaryText,
                  ),
                  onPressed: () async {
                    HapticFeedback.lightImpact();
                    final newHidden = !pin.hidden;
                    final updatedPin = await ref
                        .read(pinsProvider.notifier)
                        .togglePinVisibility(pin.id, newHidden);
                    if (!mounted) return;
                    if (updatedPin != null) {
                      setState(() => _currentPin = updatedPin);
                      if (context.mounted) {
                        AppSnackBar.show(
                          context,
                          newHidden
                              ? AppStrings.pinHiddenSuccess
                              : AppStrings.pinUnhiddenSuccess,
                        );
                      }
                    }
                  },
                ),
                compactPillAction(
                  tooltip: AppStrings.editPinTooltip,
                  icon: Icon(
                    Icons.edit_outlined,
                    size: AppDimensions.iconStandard,
                    color: primaryText,
                  ),
                  onPressed: _handleEdit,
                ),
                compactPillAction(
                  tooltip: AppStrings.deletePinTooltip,
                  tintColor: negative.withValues(alpha: 0.16),
                  icon: _isDeleting
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: negative,
                          ),
                        )
                      : Icon(
                          Icons.delete_outline_rounded,
                          size: AppDimensions.iconStandard,
                          color: negative,
                        ),
                  onPressed: _isDeleting ? null : _handleDelete,
                ),
              ],
            ],
          ),
        ],
      ),
    );

    return BackdropGroup(
      child: Stack(
        children: [
          (!widget.enableHero && routeAnim != null)
              ? FadeTransition(opacity: routeAnim, child: scaffold)
              : scaffold,
          topOverlay,
        ],
      ),
    );
  }

  Widget _buildLikeActionButton(bool isLiked, int count, bool isDark) {
    final primaryText = AppPalette.textPrimary(isDark);
    final negative = AppPalette.negative(isDark);
    final showLikeCounts = ref.watch(settingsProvider).showLikeCounts;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () async {
          HapticFeedback.lightImpact();
          final success = await ref
              .read(likesProvider.notifier)
              .toggleLike(_currentPin.id, pin: _currentPin);
          if (!success && mounted) {
            final error = ref.read(likesProvider).errorMessage;
            if (error != null) {
              AppSnackBar.show(context, error, isError: true);
            }
          }
        },
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: AppDimensions.buttonHeightLarge,
          padding: EdgeInsets.symmetric(
            horizontal: showLikeCounts ? 16 : 14,
          ),
          decoration: BoxDecoration(
            color: isLiked
                ? negative.withValues(alpha: 0.14)
                : AppPalette.card(isDark),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: AppMotion.fast,
                transitionBuilder: (child, anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: Icon(
                  isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  key: ValueKey(isLiked),
                  color: isLiked ? negative : primaryText,
                  size: AppDimensions.iconLarge,
                ),
              ),
              if (showLikeCounts) ...[
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: isLiked ? negative : primaryText,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCommentsSection(
    BuildContext context,
    bool isDark,
    ThemeState themeState,
    String? currentUserId,
    bool isPinOwner,
  ) {
    final commentsState = ref.watch(commentsProvider);
    final comments = commentsState.getComments(_currentPin.id);
    final isLoading = commentsState.isLoading(_currentPin.id);
    final isSubmitting = commentsState.isSubmitting(_currentPin.id);
    final currentUser = ref.watch(authProvider).user;
    final userAvatar = currentUser?.avatarUrl;

    final primaryText = AppPalette.textPrimary(isDark);
    final secondaryText = AppPalette.textSecondary(isDark);

    return AppSectionCard(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: AppDimensions.cardPaddingLarge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                AppStrings.comments,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: primaryText,
                ),
              ),
              if (comments.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  '${comments.length}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppPalette.textMuted(isDark),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),

          if (isLoading && comments.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: themeState.primaryColor,
                  ),
                ),
              ),
            )
          else if (comments.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                AppStrings.noCommentsYet,
                style: TextStyle(fontSize: 13, color: secondaryText),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: comments.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final comment = comments[index];
                final canDelete = currentUserId != null &&
                    (currentUserId == comment.userId || isPinOwner);
                return _buildCommentItem(comment, isDark, canDelete);
              },
            ),

          const SizedBox(height: 16),

          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: themeState.primaryColor.withValues(alpha: 0.14),
                backgroundImage: (userAvatar != null && userAvatar.isNotEmpty)
                    ? CachedNetworkImageProvider(userAvatar)
                    : null,
                child: (userAvatar == null || userAvatar.isEmpty)
                    ? Text(
                        currentUser?.displayName.isNotEmpty == true
                            ? currentUser!.displayName[0].toUpperCase()
                            : 'U',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: themeState.primaryColor,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: AppPalette.inputFill(isDark),
                    borderRadius: AppDimensions.inputBorderRadius,
                  ),
                  padding: const EdgeInsets.fromLTRB(12, 0, 4, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _commentController,
                          focusNode: _commentFocusNode,
                          style: TextStyle(fontSize: 14, color: primaryText),
                          decoration: InputDecoration(
                            hintText: AppStrings.addCommentHint,
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 10),
                          ),
                          maxLines: null,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _handlePostComment(),
                        ),
                      ),
                      SizedBox(
                        width: 36,
                        height: 36,
                        child: Center(
                          child: isSubmitting
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: themeState.primaryColor,
                                  ),
                                )
                              : IconButton(
                                  padding: EdgeInsets.zero,
                                  icon: const ScreenSpaceGradientMask(
                                    child: Icon(
                                      Icons.arrow_upward_rounded,
                                      size: 20,
                                      color: Colors.white,
                                    ),
                                  ),
                                  onPressed: _handlePostComment,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCommentItem(CommentModel comment, bool isDark, bool canDelete) {
    final authorAvatar = comment.author?.avatarUrl;
    final primaryText = AppPalette.textPrimary(isDark);
    final secondaryText = AppPalette.textSecondary(isDark);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: AppPalette.raised(isDark),
          backgroundImage: (authorAvatar != null && authorAvatar.isNotEmpty)
              ? CachedNetworkImageProvider(authorAvatar)
              : null,
          child: (authorAvatar == null || authorAvatar.isEmpty)
              ? Text(
                  comment.author?.displayName.isNotEmpty == true
                      ? comment.author!.displayName[0].toUpperCase()
                      : (comment.userId.isNotEmpty
                          ? comment.userId[0].toUpperCase()
                          : 'U'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: secondaryText,
                  ),
                )
              : null,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    comment.author?.displayName ?? AppStrings.anonymous,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: primaryText,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    comment.formattedRelativeTime,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppPalette.textMuted(isDark),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const Spacer(),
                  if (canDelete)
                    InkWell(
                      onTap: () => _handleDeleteComment(comment.id),
                      borderRadius: AppDimensions.chipBorderRadius,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: AppPalette.textMuted(isDark),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                comment.text,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: secondaryText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _handlePostComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;

    _commentController.clear();
    FocusScope.of(context).unfocus();

    final success = await ref
        .read(commentsProvider.notifier)
        .addComment(_currentPin.id, text);
    if (!success && mounted) {
      final error = ref.read(commentsProvider).errorMessage;
      if (error != null) {
        AppSnackBar.show(context, error, isError: true);
      }
    }
  }

  Future<void> _handleDeleteComment(String commentId) async {
    final confirm = await AppConfirmDialog.show(
      context,
      title: AppStrings.deleteCommentConfirmTitle,
      message: AppStrings.deleteCommentConfirmMessage,
      confirmLabel: AppStrings.delete,
      isDestructive: true,
    );

    if (confirm && mounted) {
      final success = await ref
          .read(commentsProvider.notifier)
          .deleteComment(_currentPin.id, commentId);
      if (!success && mounted) {
        final error = ref.read(commentsProvider).errorMessage;
        if (error != null) {
          AppSnackBar.show(context, error, isError: true);
        }
      }
    }
  }
}
