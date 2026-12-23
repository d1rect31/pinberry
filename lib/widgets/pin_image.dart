import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/image_memory_cache.dart';
import '../models/pin_model.dart';
import '../services/recommendation_service.dart';
import 'shimmer_loading.dart';

class PinImage extends StatefulWidget {
  final PinModel pin;
  final bool isThumbnail;
  final bool deferHighRes;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  const PinImage({
    super.key,
    required this.pin,
    this.isThumbnail = true,
    this.deferHighRes = false,
    this.fit = BoxFit.fitWidth,
    this.width,
    this.height,
    this.borderRadius,
  });

  @override
  State<PinImage> createState() => _PinImageState();
}

class _PinImageState extends State<PinImage> {
  Uint8List? _previewBytes;
  Uint8List? _highResBytes;
  String? _previewUrl;
  String? _highResUrl;
  bool _highResVisible = false;
  bool _isLoading = true;
  bool _hasError = false;
  double? _detectedRatio;
  Timer? _clearPreviewTimer;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void dispose() {
    _clearPreviewTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant PinImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pin.id != widget.pin.id ||
        oldWidget.pin.photo != widget.pin.photo ||
        oldWidget.isThumbnail != widget.isThumbnail) {
      _clearPreviewTimer?.cancel();
      _highResBytes = null;
      _highResUrl = null;
      _highResVisible = false;
      _loadImage();
    } else if (oldWidget.deferHighRes && !widget.deferHighRes && !widget.isThumbnail) {
      _fetchHighRes();
    }
  }

  void _detectThumbnailRatio(Uint8List bytes) {
    if (!widget.pin.isVideo) return;
    decodeImageFromList(bytes).then((decoded) {
      if (!mounted || decoded.height <= 0) return;
      final actualRatio = decoded.width / decoded.height;
      final currentAspect = widget.pin.aspectRatio ?? 1.0;
      if ((actualRatio < 1.0 && currentAspect > 1.0) ||
          (actualRatio > 1.0 && currentAspect < 1.0)) {
        final rounded = double.parse(actualRatio.toStringAsFixed(3));
        ImageMemoryCache.instance.putAspectRatio(widget.pin.id, rounded);
        if (mounted && _detectedRatio != rounded) {
          setState(() {
            _detectedRatio = rounded;
          });
        }
      }
    }).catchError((_) {});
  }

  void _loadImage() {
    final originalCached = ImageMemoryCache.instance.get(widget.pin.originalUrl);
    final thumbCached = ImageMemoryCache.instance.get(widget.pin.thumbnailUrl);

    if (widget.isThumbnail) {
      final cached = thumbCached ?? originalCached;
      final cachedUrl =
          thumbCached != null ? widget.pin.thumbnailUrl : widget.pin.originalUrl;
      if (cached != null) {
        if (mounted) {
          setState(() {
            _previewBytes = cached;
            _previewUrl = cachedUrl;
            _isLoading = false;
            _hasError = false;
          });
          _detectThumbnailRatio(cached);
        }
        return;
      }

      setState(() {
        _isLoading = true;
        _hasError = false;
      });

      ImageMemoryCache.instance
          .fetchAndCache(
        url: widget.pin.thumbnailUrl,
        fallbackUrl: widget.pin.originalUrl,
      )
          .then((data) {
        if (!mounted) return;
        if (data != null && data.isNotEmpty) {
          setState(() {
            _previewBytes = data;
            _previewUrl = ImageMemoryCache.instance.contains(widget.pin.thumbnailUrl)
                ? widget.pin.thumbnailUrl
                : widget.pin.originalUrl;
            _isLoading = false;
            _hasError = false;
          });
          _detectThumbnailRatio(data);
        } else {
          setState(() {
            _isLoading = false;
            _hasError = true;
          });
        }
      });
    } else {
      // Detail mode: show cached thumbnail instantly with zero mid-flight decode.
      if (originalCached != null) {
        setState(() {
          _previewBytes = thumbCached ?? originalCached;
          _previewUrl =
              thumbCached != null ? widget.pin.thumbnailUrl : widget.pin.originalUrl;
          _highResBytes = originalCached;
          _highResUrl = widget.pin.originalUrl;
          _highResVisible = true;
          _isLoading = false;
          _hasError = false;
        });
        return;
      }

      if (thumbCached != null) {
        setState(() {
          _previewBytes = thumbCached;
          _previewUrl = widget.pin.thumbnailUrl;
          _isLoading = false;
          _hasError = false;
        });
      } else {
        setState(() {
          _isLoading = true;
          _hasError = false;
        });
      }

      if (!widget.deferHighRes) {
        _fetchHighRes();
      }
    }
  }

  void _fetchHighRes() {
    if (_highResBytes != null) return;
    final originalUrl = widget.pin.originalUrl;
    ImageMemoryCache.instance
        .fetchAndCache(url: originalUrl)
        .then((origBytes) {
      if (!mounted) return;
      if (origBytes != null && origBytes.isNotEmpty) {
        setState(() {
          _highResBytes = origBytes;
          _highResUrl = originalUrl;
          _highResVisible = false;
          _isLoading = false;
          _hasError = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _highResBytes != null) {
            setState(() => _highResVisible = true);
          }
        });
        _clearPreviewTimer?.cancel();
        _clearPreviewTimer = Timer(const Duration(milliseconds: 350), () {
          if (mounted && _highResBytes != null) {
            setState(() {
              _previewBytes = null;
              _previewUrl = null;
            });
          }
        });
      } else if (_previewBytes == null) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    });
  }

  Widget _buildImage(String? url, Uint8List bytes) {
    final provider = (url != null
            ? ImageMemoryCache.instance.getImageProvider(url)
            : null) ??
        MemoryImage(bytes);
    return Image(
      image: provider,
      fit: widget.fit,
      width: widget.width ?? double.infinity,
      height: widget.height ?? double.infinity,
      gaplessPlayback: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cachedRatio = ImageMemoryCache.instance.getAspectRatio(widget.pin.id);
    final effectiveRatio = _detectedRatio ?? cachedRatio ?? widget.pin.aspectRatio;

    final safeRatio = (effectiveRatio != null && effectiveRatio > 0)
        ? effectiveRatio.clamp(
            AppConstants.pinMinAspectRatio,
            AppConstants.pinMaxAspectRatio,
          )
        : 1.0;

    Widget content;

    if (_highResBytes != null || _previewBytes != null) {
      content = Stack(
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          if (_previewBytes != null)
            _buildImage(_previewUrl, _previewBytes!),
          if (_highResBytes != null)
            _previewBytes != null
                ? AnimatedOpacity(
                    opacity: _highResVisible ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    child: _buildImage(_highResUrl, _highResBytes!),
                  )
                : _buildImage(_highResUrl, _highResBytes!),
        ],
      );
    } else if (_isLoading) {
      final dominant =
          RecommendationService.parseHexColor(widget.pin.dominantColor);
      content = Container(
        color: dominant?.withValues(alpha: 0.35) ??
            (isDark ? Colors.grey[900] : Colors.grey[200]),
        child: const ShimmerBox(
          width: double.infinity,
          height: double.infinity,
          borderRadius: 0,
        ),
      );
    } else if (_hasError) {
      content = GestureDetector(
        onTap: _loadImage,
        child: Container(
          color: isDark ? Colors.grey[900] : Colors.grey[200],
          alignment: Alignment.center,
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.refresh_rounded,
                size: 26,
                color: isDark ? Colors.grey[500] : Colors.grey[600],
              ),
              const SizedBox(height: 4),
              Text(
                AppStrings.tapToRetry,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      content = Container(
        color: isDark ? Colors.grey[900] : Colors.grey[200],
        child: Center(
          child: Icon(
            Icons.broken_image_rounded,
            color: isDark ? Colors.grey[700] : Colors.grey[400],
            size: 24,
          ),
        ),
      );
    }

    Widget wrapped = content;
    if (widget.height == null) {
      wrapped = AspectRatio(
        aspectRatio: safeRatio,
        child: content,
      );
    }

    if (widget.borderRadius != null) {
      return ClipRRect(
        borderRadius: widget.borderRadius!,
        child: wrapped,
      );
    }

    return wrapped;
  }
}
