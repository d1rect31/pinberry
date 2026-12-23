import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';

import '../core/app_strings.dart';
import '../core/image_memory_cache.dart';
import '../core/share_helper.dart';
import '../models/pin_model.dart';
import 'ui/glass_surface.dart';

class FullscreenImageViewer extends StatefulWidget {
  final PinModel pin;

  const FullscreenImageViewer({super.key, required this.pin});

  @override
  State<FullscreenImageViewer> createState() => _FullscreenImageViewerState();
}

class _FullscreenImageViewerState extends State<FullscreenImageViewer> {
  late final ImageProvider _imageProvider;
  bool _isHighResReady = false;
  ImageStream? _imageStream;
  ImageStreamListener? _imageStreamListener;

  @override
  void initState() {
    super.initState();
    final cachedBytes = ImageMemoryCache.instance.get(widget.pin.originalUrl);
    if (cachedBytes != null) {
      _imageProvider = MemoryImage(cachedBytes);
      _isHighResReady = true;
    } else {
      _imageProvider = CachedNetworkImageProvider(widget.pin.originalUrl);
      _listenToImageLoad();
    }
  }

  void _listenToImageLoad() {
    final stream = _imageProvider.resolve(ImageConfiguration.empty);
    _imageStream = stream;
    final listener = ImageStreamListener(
      (ImageInfo info, bool synchronousCall) {
        if (!mounted) return;
        setState(() {
          _isHighResReady = true;
        });
        stream.removeListener(_imageStreamListener!);
        _imageStreamListener = null;
      },
      onError: (dynamic error, StackTrace? stackTrace) {
        if (!mounted) return;
        if (_imageStreamListener != null) {
          stream.removeListener(_imageStreamListener!);
          _imageStreamListener = null;
        }
      },
    );
    _imageStreamListener = listener;
    stream.addListener(listener);
  }

  @override
  void dispose() {
    if (_imageStream != null && _imageStreamListener != null) {
      _imageStream!.removeListener(_imageStreamListener!);
    }
    _imageStreamListener = null;
    _imageStream = null;
    super.dispose();
  }

  Future<void> _shareImage(BuildContext context) async {
    await ShareHelper.sharePin(context: context, pin: widget.pin);
  }

  @override
  Widget build(BuildContext context) {
    final previewBytes = ImageMemoryCache.instance.get(widget.pin.thumbnailUrl) ??
        ImageMemoryCache.instance.get(widget.pin.originalUrl);

    final routeAnim = GlassTransitionScope.maybeOf(context);

    final viewerContent = Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Temporary Preview Thumbnail Backdrop
          // Visible only while high-res image is decoding, then fades out completely
          // so zooming, panning, and unzooming has zero ghosting or duplicate borders behind!
          if (previewBytes != null && !_isHighResReady)
            Positioned.fill(
              child: Center(
                child: Image.memory(
                  previewBytes,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
            ),

          // 2. PhotoView full-screen zoom and pan
          PhotoView(
            imageProvider: _imageProvider,
            minScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.covered * 4.0,
            initialScale: PhotoViewComputedScale.contained,
            heroAttributes: PhotoViewHeroAttributes(
              tag: 'hero-fullscreen-${widget.pin.id}',
            ),
            backgroundDecoration: const BoxDecoration(color: Colors.transparent),
            enableRotation: false,
            loadingBuilder: (context, event) {
              // Floating bottom progress badge while loading high resolution
              if (_isHighResReady) return const SizedBox.shrink();

              return Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 40),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            value: event == null || event.expectedTotalBytes == null
                                ? null
                                : event.cumulativeBytesLoaded / event.expectedTotalBytes!,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(AppStrings.loadingFullResolution,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
            errorBuilder: (context, error, stackTrace) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.broken_image_rounded,
                      size: 48,
                      color: Colors.grey,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppStrings.failedToLoadFullImage,
                      style: TextStyle(color: Colors.grey[400]),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );

    return BackdropGroup(
      child: Stack(
        children: [
          routeAnim != null
              ? FadeTransition(opacity: routeAnim, child: viewerContent)
              : viewerContent,
          // 3. Top App Bar Controls kept outside FadeTransition for blur-safe reveal
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GlassIconButton(
                      useBackdropGroup: true,
                      tintColor: Colors.black.withValues(alpha: 0.48),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    GlassIconButton(
                      useBackdropGroup: true,
                      tintColor: Colors.black.withValues(alpha: 0.48),
                      icon: const Icon(
                        Icons.share_outlined,
                        color: Colors.white,
                        size: 18,
                      ),
                      tooltip: AppStrings.sharePinTooltip,
                      onPressed: () => _shareImage(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
