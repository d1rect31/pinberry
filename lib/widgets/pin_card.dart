import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/app_dimensions.dart';
import '../core/image_memory_cache.dart';
import '../core/theme.dart';
import '../models/pin_model.dart';
import '../providers/likes_provider.dart';
import '../services/pin_navigation_controller.dart';
import 'pin_image.dart';

/// Stateless lightweight Hero shuttle that flies only the already-decoded
/// cached thumbnail [MemoryImage] and smoothly morphs its corner radius from
/// feed pin radius (`10px`) to opened detail radius (`16px`).
Widget buildPinHeroShuttle({
  required PinModel pin,
  required Animation<double> animation,
  required BuildContext toHeroContext,
}) {
  final provider =
      ImageMemoryCache.instance.getImageProvider(pin.thumbnailUrl) ??
          ImageMemoryCache.instance.getImageProvider(pin.originalUrl);

  if (provider == null) {
    return toHeroContext.widget;
  }

  return AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      final radius = BorderRadius.lerp(
        AppDimensions.pinBorderRadius,
        AppDimensions.cardBorderRadius,
        animation.value,
      )!;
      return ClipRRect(
        borderRadius: radius,
        child: child,
      );
    },
    child: Image(
      image: provider,
      fit: BoxFit.cover,
      gaplessPlayback: true,
    ),
  );
}

class PinCard extends ConsumerStatefulWidget {
  final PinModel pin;
  final String? heroTag;
  final bool enableHero;

  const PinCard({
    super.key,
    required this.pin,
    this.heroTag,
    this.enableHero = true,
  });

  @override
  ConsumerState<PinCard> createState() => _PinCardState();
}

class _PinCardState extends ConsumerState<PinCard> {
  bool _pressed = false;
  final GlobalKey _heroKey = GlobalKey();
  late final String _instanceHeroTag =
      widget.heroTag ?? 'pin-card-${identityHashCode(this)}-${widget.pin.id}';

  void _onTap() {
    PinNavigationController.instance.openPin(
      context,
      widget.pin,
      sourceCardKey: _heroKey,
      heroTag: _instanceHeroTag,
      enableHero: widget.enableHero,
    );
  }

  Widget _buildImageStack(bool isLiked) {
    return Stack(
      alignment: Alignment.bottomRight,
      children: [
        PinImage(
          pin: widget.pin,
          isThumbnail: true,
          fit: BoxFit.fitWidth,
          width: double.infinity,
        ),
        if (widget.pin.isVideo)
          Positioned(
            bottom: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                size: 14,
                color: Colors.white,
              ),
            ),
          ),
        if (isLiked)
          Positioned(
            bottom: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.65),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.favorite_rounded,
                size: 13,
                color: Colors.redAccent,
              ),
            ),
          ),
        if (widget.pin.hidden)
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.65),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.visibility_off_rounded,
                size: 13,
                color: Colors.white,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLiked = ref.watch(
      likesProvider.select((s) => s.isPinLiked(widget.pin.id)),
    );

    final media = KeyedSubtree(
      key: _heroKey,
      child: _buildImageStack(isLiked),
    );

    return RepaintBoundary(
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          setState(() => _pressed = false);
          _onTap();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? AppMotion.pressScale : 1.0,
          duration: AppMotion.fast,
          curve: AppMotion.curve,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: AppDimensions.pinBorderRadius,
              color: AppPalette.card(isDark),
            ),
            clipBehavior: Clip.antiAlias,
            child: widget.enableHero
                ? Hero(
                    tag: _instanceHeroTag,
                    flightShuttleBuilder: (
                      flightContext,
                      animation,
                      direction,
                      fromHeroContext,
                      toHeroContext,
                    ) =>
                        buildPinHeroShuttle(
                      pin: widget.pin,
                      animation: animation,
                      toHeroContext: toHeroContext,
                    ),
                    child: media,
                  )
                : media,
          ),
        ),
      ),
    );
  }
}
