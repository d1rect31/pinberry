import 'package:flutter/material.dart';
import '../core/app_dimensions.dart';
import '../core/theme.dart';
import '../models/album_model.dart';
import '../models/pin_model.dart';
import '../screens/album_detail_screen.dart';
import 'pin_image.dart';

class AlbumCard extends StatefulWidget {
  final AlbumModel album;
  final VoidCallback? onTap;

  const AlbumCard({
    super.key,
    required this.album,
    this.onTap,
  });

  @override
  State<AlbumCard> createState() => _AlbumCardState();
}

class _AlbumCardState extends State<AlbumCard> {
  bool _pressed = false;

  void _handleTap() {
    if (widget.onTap != null) {
      widget.onTap!();
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AlbumDetailScreen(album: widget.album),
        ),
      );
    }
  }

  Widget _buildCollage(List<PinModel> pins) {
    if (pins.isEmpty) {
      return Container(
        color: AppPalette.raised(Theme.of(context).brightness == Brightness.dark),
        child: const Center(
          child: Icon(Icons.collections_outlined, size: 36, color: Colors.white38),
        ),
      );
    }

    if (pins.length == 1) {
      return PinImage(
        pin: pins[0],
        isThumbnail: true,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    }

    if (pins.length == 2) {
      return Row(
        children: [
          Expanded(
            child: PinImage(
              pin: pins[0],
              isThumbnail: true,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),
          ),
          const SizedBox(width: 1.5),
          Expanded(
            child: PinImage(
              pin: pins[1],
              isThumbnail: true,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),
          ),
        ],
      );
    }

    if (pins.length == 3) {
      return Row(
        children: [
          Expanded(
            child: PinImage(
              pin: pins[0],
              isThumbnail: true,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),
          ),
          const SizedBox(width: 1.5),
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: PinImage(
                    pin: pins[1],
                    isThumbnail: true,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
                const SizedBox(height: 1.5),
                Expanded(
                  child: PinImage(
                    pin: pins[2],
                    isThumbnail: true,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    // 4+ pins: 2x2 collage
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: PinImage(
                  pin: pins[0],
                  isThumbnail: true,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                ),
              ),
              const SizedBox(width: 1.5),
              Expanded(
                child: PinImage(
                  pin: pins[1],
                  isThumbnail: true,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 1.5),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: PinImage(
                  pin: pins[2],
                  isThumbnail: true,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                ),
              ),
              const SizedBox(width: 1.5),
              Expanded(
                child: PinImage(
                  pin: pins[3],
                  isThumbnail: true,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final count = widget.album.pinIds.length;

    return RepaintBoundary(
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          setState(() => _pressed = false);
          _handleTap();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? AppMotion.pressScale : 1.0,
          duration: AppMotion.fast,
          curve: AppMotion.curve,
          child: Container(
          decoration: BoxDecoration(
            borderRadius: AppDimensions.cardBorderRadius,
            color: AppPalette.card(isDark),
          ),
          clipBehavior: Clip.antiAlias,
          child: AspectRatio(
            aspectRatio: AppDimensions.gridAspectRatioSquare, // Clean square collage
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 1. Collage Pins
                _buildCollage(widget.album.pins),

                // 2. Darkened Scrim Overlay
                Container(
                  color: Colors.black.withValues(alpha: 0.45),
                ),

                // 3. Centered Title and +N Count
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.album.title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.0,
                            shadows: [
                              Shadow(
                                color: Colors.black54,
                                blurRadius: 4,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                        ),
                        if (count > 0) ...[
                          const SizedBox(height: 4),
                          Text(
                            '+$count',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              fontFeatures: [FontFeature.tabularFigures()],
                              shadows: [
                                Shadow(
                                  color: Colors.black54,
                                  blurRadius: 3,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (widget.album.hidden)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(
                        Icons.visibility_off_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
