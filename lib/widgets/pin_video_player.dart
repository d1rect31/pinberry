import 'dart:async';
import 'package:chewie/chewie.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/image_memory_cache.dart';
import '../core/pocketbase_client.dart';
import '../core/video_disk_cache.dart';
import '../models/pin_model.dart';
import '../providers/theme_provider.dart';
import 'pin_image.dart';

class PinVideoPlayer extends ConsumerStatefulWidget {
  final PinModel pin;
  final bool autoPlay;
  final bool looping;
  final double? aspectRatio;
  final BorderRadius? borderRadius;
  final bool showCloseButton;
  final VoidCallback? onClose;

  const PinVideoPlayer({
    super.key,
    required this.pin,
    this.autoPlay = true,
    this.looping = true,
    this.aspectRatio,
    this.borderRadius,
    this.showCloseButton = false,
    this.onClose,
  });

  @override
  ConsumerState<PinVideoPlayer> createState() => _PinVideoPlayerState();
}

class _PinVideoPlayerState extends ConsumerState<PinVideoPlayer> {
  VideoPlayerController? _videoPlayerController;
  ChewieController? _chewieController;
  bool _isInitializing = true;
  bool _hasError = false;
  String? _errorMessage;
  double _bufferProgress = 0.0;
  Timer? _loadingTimer;
  int _loadingSeconds = 0;
  bool _isCachedLocally = false;
  double _downloadProgress = 0.0;
  bool _isDownloading = false;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  @override
  void didUpdateWidget(covariant PinVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pin.id != widget.pin.id || oldWidget.pin.video != widget.pin.video) {
      _disposeControllers();
      _initPlayer();
    }
  }

  void _startLoadingTimer() {
    _loadingTimer?.cancel();
    _loadingSeconds = 0;
    _loadingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted && _isInitializing) {
        setState(() {
          _loadingSeconds++;
        });
      } else {
        timer.cancel();
      }
    });
  }

  void _onControllerUpdate() {
    if (!mounted || _videoPlayerController == null) return;
    final value = _videoPlayerController!.value;
    if (value.isInitialized && value.duration.inMilliseconds > 0 && value.buffered.isNotEmpty) {
      final bufferedMs = value.buffered.last.end.inMilliseconds;
      final totalMs = value.duration.inMilliseconds;
      final progress = (bufferedMs / totalMs).clamp(0.0, 1.0);
      if ((progress - _bufferProgress).abs() > AppConstants.videoBufferProgressThreshold) {
        setState(() {
          _bufferProgress = progress;
        });
      }
    }
  }

  Future<void> _initPlayer() async {
    final videoUrl = widget.pin.videoUrl;
    if (videoUrl.isEmpty) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _hasError = true;
          _errorMessage = AppStrings.noVideoSourceFound;
        });
      }
      return;
    }

    _loadingTimer?.cancel();
    _startLoadingTimer();

    setState(() {
      _isInitializing = true;
      _hasError = false;
      _errorMessage = null;
      _bufferProgress = 0.0;
    });

    VideoPlayerController? controller;

    // 1. Check if the video is already cached on local device storage
    final cachedFile = await VideoDiskCache.instance.getCachedFile(widget.pin.id, widget.pin.video);
    if (cachedFile != null) {
      try {
        if (kDebugMode) {
          debugPrint('[PinVideoPlayer] Playing video from disk cache: ${cachedFile.path}');
        }
        controller = VideoPlayerController.file(cachedFile);
        _videoPlayerController = controller;
        controller.addListener(_onControllerUpdate);

        await controller.initialize().timeout(AppConstants.videoLocalInitTimeout);
        _isCachedLocally = true;
        _setupChewie(controller);
        return;
      } catch (diskErr) {
        if (kDebugMode) {
          debugPrint('[PinVideoPlayer] Failed playing from disk, falling back to network: $diskErr');
        }
        controller?.removeListener(_onControllerUpdate);
        controller?.dispose();
        controller = null;
        _videoPlayerController = null;
      }
    }

    // 2. Play via network stream and simultaneously cache to disk in background
    final token = PocketBaseService.instance.pb.authStore.token;
    final headers = <String, String>{};
    if (token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    // Start background download to persistent disk cache with foreground priority
    _startForegroundDownload(videoUrl);

    try {
      controller = VideoPlayerController.networkUrl(
        Uri.parse(videoUrl),
        httpHeaders: headers,
      );
      _videoPlayerController = controller;
      controller.addListener(_onControllerUpdate);

      await controller.initialize().timeout(AppConstants.videoNetworkInitTimeout);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PinVideoPlayer] Video network init failed on $videoUrl ($e)');
      }

      controller?.removeListener(_onControllerUpdate);
      controller?.dispose();
      controller = null;
      _videoPlayerController = null;
      _loadingTimer?.cancel();

      // Check if background download completed in the meantime
      final lateCache = await VideoDiskCache.instance.getCachedFile(widget.pin.id, widget.pin.video);
      if (lateCache != null && mounted) {
        _initPlayer();
        return;
      }

      if (mounted) {
        setState(() {
          _isInitializing = false;
          _hasError = true;
          _errorMessage = 'Slow connection. Tap below to download & play.';
        });
      }
      return;
    }

    _setupChewie(controller);
  }

  void _onProgressUpdate(int received, int total) {
    if (mounted && total > 0) {
      setState(() {
        _downloadProgress = (received / total).clamp(0.0, 1.0);
      });
    }
  }

  void _startForegroundDownload(String videoUrl) {
    if (_isDownloading) return;
    _isDownloading = true;

    // Read any existing progress if download was already ongoing in background
    final existingRatio = VideoDiskCache.instance.getProgressRatio(widget.pin.id, widget.pin.video);
    _downloadProgress = existingRatio ?? 0.0;

    VideoDiskCache.instance.downloadAndCache(
      pinId: widget.pin.id,
      filename: widget.pin.video,
      url: videoUrl,
      isForeground: true,
      onProgress: _onProgressUpdate,
    ).then((file) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
          if (file != null) {
            _isCachedLocally = true;
          }
        });
      }
    }).catchError((_) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
        });
      }
    });
  }

  Future<void> _downloadAndPlayLocally() async {
    setState(() {
      _isInitializing = true;
      _hasError = false;
      _errorMessage = null;
      _isDownloading = true;
    });

    final file = await VideoDiskCache.instance.downloadAndCache(
      pinId: widget.pin.id,
      filename: widget.pin.video,
      url: widget.pin.videoUrl,
      isForeground: true,
      onProgress: _onProgressUpdate,
    );

    if (file != null && mounted) {
      setState(() {
        _isDownloading = false;
        _isCachedLocally = true;
      });
      _initPlayer();
    } else if (mounted) {
      setState(() {
        _isInitializing = false;
        _isDownloading = false;
        _hasError = true;
        _errorMessage = AppStrings.downloadFailedCheckConnection;
      });
    }
  }

  void _setupChewie(VideoPlayerController controller) {
    _loadingTimer?.cancel();

    if (!mounted) {
      controller.removeListener(_onControllerUpdate);
      controller.dispose();
      return;
    }

    try {
      final theme = ref.read(themeProvider);
      final primaryColor = theme.primaryColor;

      final chewie = ChewieController(
        videoPlayerController: controller,
        autoPlay: widget.autoPlay,
        looping: widget.looping,
        aspectRatio: widget.aspectRatio ??
            (controller.value.aspectRatio > 0 ? controller.value.aspectRatio : 16 / 9),
        showControls: true,
        allowFullScreen: true,
        allowMuting: true,
        allowPlaybackSpeedChanging: false,
        routePageBuilder: (fullscreenContext, animation, secondaryAnimation, controllerProvider) {
          return AnimatedBuilder(
            animation: animation,
            builder: (context, child) {
              return Scaffold(
                backgroundColor: Colors.black,
                resizeToAvoidBottomInset: false,
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(child: controllerProvider),
                    Positioned(
                      top: MediaQuery.of(fullscreenContext).padding.top + 8,
                      left: 12,
                      child: SafeArea(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              Navigator.of(fullscreenContext).pop();
                            },
                            borderRadius: BorderRadius.circular(24),
                            splashColor: Colors.transparent,
                            highlightColor: Colors.transparent,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
        materialProgressColors: ChewieProgressColors(
          playedColor: primaryColor,
          handleColor: primaryColor,
          bufferedColor: Colors.white.withValues(alpha: 0.35),
          backgroundColor: Colors.white.withValues(alpha: 0.15),
        ),
        errorBuilder: (context, errorMessage) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 36),
                  const SizedBox(height: 8),
                  Text(
                    AppStrings.errorPlayingVideo(errorMessage),
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _initPlayer,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: Text(AppStrings.retry),
                  ),
                ],
              ),
            ),
          );
        },
      );

      setState(() {
        _chewieController = chewie;
        _isInitializing = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _hasError = true;
          _errorMessage = e.toString();
        });
      }
    }
  }

  void _disposeControllers() {
    _loadingTimer?.cancel();
    VideoDiskCache.instance.removeProgressListener(widget.pin.id, widget.pin.video, _onProgressUpdate);
    _videoPlayerController?.removeListener(_onControllerUpdate);
    _chewieController?.dispose();
    _chewieController = null;
    _videoPlayerController?.dispose();
    _videoPlayerController = null;
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? BorderRadius.circular(20);
    final primaryColor = ref.watch(themeProvider).primaryColor;

    Widget playerWidget;

    if (_hasError) {
      // Discarded / Timeout video state: show retry and download-to-disk options
      playerWidget = Stack(
        alignment: Alignment.center,
        children: [
          PinImage(
            pin: widget.pin,
            isThumbnail: false,
            fit: BoxFit.cover,
            width: double.infinity,
          ),
          Container(
            color: Colors.black.withValues(alpha: 0.55),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_isDownloading) ...[
                  SizedBox(
                    width: 36,
                    height: 36,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      value: _downloadProgress > 0 ? _downloadProgress : null,
                      valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    AppStrings.downloadingVideoPercent((_downloadProgress * 100).toInt()),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppStrings.savingToLocalDiskOffline,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 11,
                    ),
                  ),
                ] else ...[
                  const Icon(Icons.signal_cellular_connected_no_internet_4_bar_rounded,
                      color: Colors.amberAccent, size: 36),
                  const SizedBox(height: 10),
                  Text(
                    _errorMessage ?? AppStrings.slowCellularConnection,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _downloadAndPlayLocally,
                        icon: const Icon(Icons.download_for_offline_rounded, size: 18),
                        label: Text(AppStrings.downloadAndPlayDisk),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _initPlayer,
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: Text(AppStrings.retryStream),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    } else if (_isInitializing || _chewieController == null) {
      // Sleek loading overlay with download/buffering feedback over the thumbnail
      playerWidget = Stack(
        alignment: Alignment.center,
        children: [
          PinImage(
            pin: widget.pin,
            isThumbnail: false,
            fit: BoxFit.cover,
            width: double.infinity,
          ),
          Container(
            color: Colors.black.withValues(alpha: 0.35),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    value: _downloadProgress > 0
                        ? _downloadProgress
                        : _bufferProgress > 0
                            ? _bufferProgress
                            : null,
                    valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _isDownloading && _downloadProgress > 0
                      ? AppStrings.cachingToDiskPercent((_downloadProgress * 100).toInt())
                      : _bufferProgress > 0
                          ? AppStrings.bufferingPercent((_bufferProgress * 100).toInt())
                          : _loadingSeconds > 2
                              ? AppStrings.loadingVideoSeconds(_loadingSeconds)
                              : AppStrings.loadingVideo,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      playerWidget = Stack(
        alignment: Alignment.topRight,
        children: [
          Chewie(controller: _chewieController!),
          if (kDebugMode && _isCachedLocally)
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.offline_pin_rounded, color: Colors.greenAccent, size: 14),
                    SizedBox(width: 4),
                    Text(
                      AppStrings.cachedOffline,
                      style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    }

    final cachedRatio = ImageMemoryCache.instance.getAspectRatio(widget.pin.id);
    final fallbackRatio = cachedRatio ?? widget.pin.aspectRatio;
    final ratio = widget.aspectRatio ??
        (_videoPlayerController?.value.isInitialized == true &&
                _videoPlayerController!.value.aspectRatio > 0
            ? _videoPlayerController!.value.aspectRatio
            : (fallbackRatio != null && fallbackRatio > 0
                ? fallbackRatio
                : 16 / 9));

    Widget wrappedPlayer = playerWidget;
    if (widget.showCloseButton) {
      wrappedPlayer = Stack(
        fit: StackFit.passthrough,
        children: [
          wrappedPlayer,
          Positioned(
            top: 10,
            left: 10,
            child: GestureDetector(
              onTap: widget.onClose ?? () => Navigator.of(context).maybePop(),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return ClipRRect(
      borderRadius: radius,
      child: AspectRatio(
        aspectRatio: ratio > 0 ? ratio : 16 / 9,
        child: wrappedPlayer,
      ),
    );
  }
}
