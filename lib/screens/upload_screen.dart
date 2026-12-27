import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart' as dio_pkg;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_compress/video_compress.dart';
import 'package:video_player/video_player.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/image_memory_cache.dart';
import '../core/theme.dart';
import '../models/upload_draft_item.dart';
import '../providers/auth_provider.dart';
import '../providers/pins_provider.dart';
import '../providers/server_config_provider.dart';
import '../providers/settings_provider.dart';
import '../services/image_crop_service.dart';
import '../services/tagging_service.dart';
import '../widgets/app_confirm_dialog.dart';
import '../widgets/pattern_background.dart';
import '../widgets/ui/app_button.dart';
import '../widgets/ui/app_controls.dart';
import '../widgets/ui/glass_surface.dart';
import '../widgets/ui/telegram_radial_progress.dart';

class UploadScreen extends ConsumerStatefulWidget {
  final bool autoOpenGallery;

  const UploadScreen({super.key, this.autoOpenGallery = true});

  @override
  ConsumerState<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends ConsumerState<UploadScreen> {
  final _titleController = TextEditingController();
  final _titleFocusNode = FocusNode();
  final _descriptionController = TextEditingController();
  final _tagInputController = TextEditingController();
  final _tagFocusNode = FocusNode();
  final _pageController = PageController();
  final _filmstripController = ScrollController();
  final _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();

  final List<UploadDraftItem> _items = [];
  int _activeIndex = 0;
  bool _suppressTextSync = false;

  // Bounded AI auto-tagging queue
  final List<UploadDraftItem> _tagQueue = [];
  int _activeTagRequests = 0;

  // Non-blocking sequential video preparation queue
  final List<UploadDraftItem> _videoPrepQueue = [];
  UploadDraftItem? _currentPrepItem;
  bool _isPumpingVideos = false;
  DateTime _lastPrepProgressAt = DateTime.now();
  double _lastPrepProgressValue = -1;
  Subscription? _compressionSubscription;

  // Upload state
  bool _isUploading = false;
  int _uploadStep = 0;
  int _uploadTotal = 0;
  dio_pkg.CancelToken? _activeUploadCancelToken;
  UploadDraftItem? _activeUploadItem;
  bool _showMissingTitleErrors = false;
  String? _batchError;
  int _nextItemId = 0;

  @override
  void initState() {
    super.initState();
    _titleController.addListener(_onTextChanged);
    _descriptionController.addListener(_onTextChanged);

    if (!kIsWeb) {
      _compressionSubscription =
          VideoCompress.compressProgress$.subscribe((progress) {
        final item = _currentPrepItem;
        if (!mounted || item == null || item.isCancelled) return;
        final normalized = (progress / 100.0).clamp(0.0, 0.99);
        if ((normalized - _lastPrepProgressValue).abs() > 0.002) {
          _lastPrepProgressValue = normalized;
          _lastPrepProgressAt = DateTime.now();
        }
        if ((item.progress - normalized).abs() >= 0.01) {
          setState(() => item.progress = normalized);
        }
      });
    }

    if (widget.autoOpenGallery) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickFromGallery();
      });
    }
  }

  @override
  void dispose() {
    _tagQueue.clear();
    _videoPrepQueue.clear();
    _activeUploadCancelToken?.cancel();
    if (!kIsWeb) {
      _compressionSubscription?.unsubscribe();
      _safeCancelCompression();
      _safeDeleteVideoCache();
    }
    _titleController.dispose();
    _titleFocusNode.dispose();
    _descriptionController.dispose();
    _tagInputController.dispose();
    _tagFocusNode.dispose();
    _pageController.dispose();
    _filmstripController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _safeCancelCompression() async {
    try {
      await VideoCompress.cancelCompression();
    } catch (_) {
      // video_compress 3.1.3 on Android can reply with kotlin.Unit on MethodChannel.
    }
  }

  Future<void> _safeDeleteVideoCache() async {
    try {
      await VideoCompress.deleteAllCache();
    } catch (_) {}
  }

  void _onTextChanged() {
    if (_suppressTextSync || _items.isEmpty) return;
    final item = _items[_activeIndex];
    item.title = _titleController.text;
    item.description = _descriptionController.text;
    if (_showMissingTitleErrors && findFirstMissingTitleIndex(_items) == -1) {
      setState(() => _showMissingTitleErrors = false);
    } else if (_showMissingTitleErrors && item.title.trim().isNotEmpty) {
      setState(() {});
    }
  }

  void _syncControllersToActive() {
    _suppressTextSync = true;
    if (_items.isEmpty) {
      _titleController.clear();
      _descriptionController.clear();
    } else {
      final item = _items[_activeIndex];
      _titleController.text = item.title;
      _descriptionController.text = item.description;
    }
    _suppressTextSync = false;
  }

  void _jumpPageSafe(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pageController.hasClients && _items.isNotEmpty) {
        _pageController.jumpToPage(index.clamp(0, _items.length - 1));
      }
    });
  }

  void _selectIndex(int index) {
    if (index == _activeIndex || index < 0 || index >= _items.length) return;
    _onTextChanged();
    setState(() {
      _activeIndex = index;
      _syncControllersToActive();
    });
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: AppMotion.medium,
        curve: AppMotion.curve,
      );
    }
    if (_filmstripController.hasClients) {
      final target = (index * 74.0) - 96.0;
      _filmstripController.animateTo(
        target.clamp(0.0, _filmstripController.position.maxScrollExtent),
        duration: AppMotion.medium,
        curve: AppMotion.curve,
      );
    }
  }

  Future<String> _extractDominantColor(Uint8List imageBytes) async {
    try {
      final codec = await ui.instantiateImageCodec(
        imageBytes,
        targetWidth: 64,
        targetHeight: 64,
      );
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final ByteData? byteData;
      try {
        byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      } finally {
        image.dispose();
        codec.dispose();
      }
      if (byteData == null) return '#7c4dff';

      final bytes = byteData.buffer.asUint8List();
      final colorCounts = <int, int>{};
      int totalR = 0, totalG = 0, totalB = 0, totalCount = 0;

      for (int i = 0; i < bytes.length; i += 4) {
        final r = bytes[i];
        final g = bytes[i + 1];
        final b = bytes[i + 2];
        final a = bytes[i + 3];
        if (a < 128) continue;
        if (r > 245 && g > 245 && b > 245) continue;
        if (r < 15 && g < 15 && b < 15) continue;

        final qr = (r ~/ 16) * 16;
        final qg = (g ~/ 16) * 16;
        final qb = (b ~/ 16) * 16;
        final key = (qr << 16) | (qg << 8) | qb;
        colorCounts[key] = (colorCounts[key] ?? 0) + 1;
        totalR += r;
        totalG += g;
        totalB += b;
        totalCount++;
      }

      if (colorCounts.isNotEmpty) {
        final bestKey = colorCounts.entries
            .reduce((a, b) => a.value > b.value ? a : b)
            .key;
        final r = (bestKey >> 16) & 0xFF;
        final g = (bestKey >> 8) & 0xFF;
        final b = bestKey & 0xFF;
        return '#${r.toRadixString(16).padLeft(2, '0')}${g.toRadixString(16).padLeft(2, '0')}${b.toRadixString(16).padLeft(2, '0')}';
      } else if (totalCount > 0) {
        final r = totalR ~/ totalCount;
        final g = totalG ~/ totalCount;
        final b = totalB ~/ totalCount;
        return '#${r.toRadixString(16).padLeft(2, '0')}${g.toRadixString(16).padLeft(2, '0')}${b.toRadixString(16).padLeft(2, '0')}';
      }
    } catch (_) {}
    return '#7c4dff';
  }

  Future<double?> _decodeAspectRatio(Uint8List bytes) async {
    try {
      final decoded = await decodeImageFromList(bytes);
      try {
        if (decoded.height > 0) {
          return double.parse(
            (decoded.width / decoded.height).toStringAsFixed(3),
          );
        }
      } finally {
        decoded.dispose();
      }
    } catch (_) {}
    return null;
  }

  bool get _canAutoTag =>
      ref.read(settingsProvider).isAutoTaggingEnabled &&
      ref.read(serverConfigProvider).capabilities.supportsAiTagging;

  void _enqueueAutoTag(UploadDraftItem item, {bool force = false}) {
    if (!force && !_canAutoTag) return;
    if (force && !ref.read(serverConfigProvider).capabilities.supportsAiTagging) {
      return;
    }
    if (item.imageBytes.isEmpty) return;

    item.tagGeneration++;
    item.suggestRegenTags = false;
    item.isTagging = true;
    if (!_tagQueue.contains(item)) {
      _tagQueue.add(item);
    }
    if (mounted) setState(() {});
    _pumpTagQueue();
  }

  void _pumpTagQueue() {
    while (_activeTagRequests < AppConstants.maxConcurrentAutoTagRequests &&
        _tagQueue.isNotEmpty) {
      int nextIdx = 0;
      if (_items.isNotEmpty && _activeIndex < _items.length) {
        final active = _items[_activeIndex];
        final activeQueueIdx = _tagQueue.indexOf(active);
        if (activeQueueIdx != -1) nextIdx = activeQueueIdx;
      }

      final item = _tagQueue.removeAt(nextIdx);
      if (!_items.contains(item)) continue;

      final gen = item.tagGeneration;
      final bytes = item.imageBytes;
      _activeTagRequests++;

      TaggingService.generateTags(bytes).then((generated) {
        if (!mounted || !_items.contains(item) || item.tagGeneration != gen) {
          return;
        }
        setState(() {
          for (final tag in generated) {
            if (!item.tags.contains(tag)) {
              item.tags.add(tag);
            }
          }
          item.isTagging = false;
        });
      }).catchError((_) {
        if (mounted && _items.contains(item) && item.tagGeneration == gen) {
          setState(() => item.isTagging = false);
        }
      }).whenComplete(() {
        _activeTagRequests--;
        if (mounted && !_isUploading) _pumpTagQueue();
      });
    }
  }

  Future<UploadDraftItem?> _processPhotoFile(XFile file) async {
    final bytes = await file.readAsBytes();
    if (bytes.lengthInBytes > AppConstants.maxPhotoFileSize) {
      if (mounted) {
        AppSnackBar.show(context, AppStrings.photoFileTooLarge, isError: true);
      }
      return null;
    }

    final ratio = await _decodeAspectRatio(bytes);
    final dominantColor = await _extractDominantColor(bytes);

    return UploadDraftItem(
      id: 'draft_${++_nextItemId}_${DateTime.now().microsecondsSinceEpoch}',
      isVideo: false,
      originalPath: file.path.isNotEmpty ? file.path : null,
      activePath: file.path.isNotEmpty ? file.path : null,
      imageBytes: bytes,
      imageName: file.name.isNotEmpty ? file.name : 'image.jpg',
      aspectRatio: ratio,
      dominantColor: dominantColor,
      isPrepared: true,
      progress: 0.0,
      status: UploadItemStatus.idle,
    );
  }

  Future<Uint8List> _generateFallbackVideoThumbnail({
    double aspectRatio = 16 / 9,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const width = 720.0;
    final height = width / (aspectRatio > 0 ? aspectRatio : 1.77);

    final paint = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(width, height),
        const [Color(0xFF1E1F26), Color(0xFF111216)],
      );
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), paint);

    final center = Offset(width / 2, height / 2);
    canvas.drawCircle(
      center,
      40,
      Paint()..color = Colors.white.withValues(alpha: 0.14),
    );
    final path = Path()
      ..moveTo(center.dx - 10, center.dy - 15)
      ..lineTo(center.dx + 16, center.dy)
      ..lineTo(center.dx - 10, center.dy + 15)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white.withValues(alpha: 0.85));

    final picture = recorder.endRecording();
    final img = await picture.toImage(width.toInt(), height.toInt());
    try {
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      return byteData!.buffer.asUint8List();
    } finally {
      img.dispose();
      picture.dispose();
    }
  }

  UploadDraftItem _createPendingVideoItem(XFile video) {
    final name = video.name.endsWith('.mp4') ? video.name : '${video.name}.mp4';
    return UploadDraftItem(
      id: 'draft_${++_nextItemId}_${DateTime.now().microsecondsSinceEpoch}',
      isVideo: true,
      originalPath: video.path,
      activePath: video.path,
      imageBytes: Uint8List(0),
      imageName: 'thumb_${DateTime.now().millisecondsSinceEpoch}.jpg',
      videoName: name,
      aspectRatio: 16 / 9,
      isPrepared: false,
      progress: 0.0,
      status: UploadItemStatus.preparing,
    );
  }

  void _enqueueVideoPreparation(UploadDraftItem item) {
    if (!_videoPrepQueue.contains(item)) {
      _videoPrepQueue.add(item);
    }
    if (!_isPumpingVideos) {
      _pumpVideoPrepQueue();
    }
  }

  Future<void> _pumpVideoPrepQueue() async {
    if (_isPumpingVideos) return;
    _isPumpingVideos = true;

    while (_videoPrepQueue.isNotEmpty && mounted) {
      final item = _videoPrepQueue.removeAt(0);
      if (item.isCancelled || !_items.contains(item)) continue;
      _currentPrepItem = item;
      try {
        await _prepareVideoItem(item);
      } finally {
        if (_currentPrepItem == item) _currentPrepItem = null;
      }
    }

    _isPumpingVideos = false;
  }

  Future<void> _prepareVideoItem(UploadDraftItem item) async {
    final path = item.originalPath;
    if (path == null || path.isEmpty) {
      _failVideoPrep(item, AppStrings.videoNotReady);
      return;
    }

    try {
      if (kIsWeb) {
        final controller = VideoPlayerController.networkUrl(Uri.parse(path));
        await controller.initialize();
        final durationMs = controller.value.duration.inMilliseconds;
        if (durationMs > 30500) {
          controller.dispose();
          _rejectOversizedVideo(
            item,
            AppStrings.videoDurationLimitExceeded(
              (durationMs / 1000).toStringAsFixed(1),
            ),
          );
          return;
        }
        final ratio = double.parse(
          (controller.value.aspectRatio > 0
                  ? controller.value.aspectRatio
                  : 16 / 9)
              .toStringAsFixed(3),
        );
        controller.dispose();

        final vidBytes = await XFile(path).readAsBytes();
        if (vidBytes.lengthInBytes > AppConstants.maxVideoFileSize) {
          _rejectOversizedVideo(item, AppStrings.videoFileTooLarge);
          return;
        }
        final thumbBytes =
            await _generateFallbackVideoThumbnail(aspectRatio: ratio);
        final dominantColor = await _extractDominantColor(thumbBytes);
        if (!mounted || item.isCancelled || !_items.contains(item)) return;

        setState(() {
          item.imageBytes = thumbBytes;
          item.imageName = 'thumb_${DateTime.now().millisecondsSinceEpoch}.png';
          item.videoBytes = vidBytes;
          item.aspectRatio = ratio;
          item.dominantColor = dominantColor;
          item.videoDurationSeconds = durationMs / 1000.0;
          item.progress = 1.0;
          item.isPrepared = true;
          item.status = UploadItemStatus.idle;
        });
        _enqueueAutoTag(item);
        return;
      }

      // Native Mobile (Android / iOS)
      final rawFile = File(path);
      final rawSize = await rawFile.length();

      MediaInfo? info;
      try {
        info = await VideoCompress.getMediaInfo(path)
            .timeout(const Duration(seconds: 6));
      } catch (_) {}

      final durationMs = info?.duration ?? 0;
      if (durationMs > 30500) {
        HapticFeedback.heavyImpact();
        _rejectOversizedVideo(
          item,
          AppStrings.videoDurationLimitExceeded(
            (durationMs / 1000).toStringAsFixed(1),
          ),
        );
        return;
      }

      // Extract fast thumbnail early so the user sees the frame behind the wheel.
      Uint8List? thumbBytes;
      try {
        final thumbFile = await VideoCompress.getFileThumbnail(
          path,
          quality: 85,
          position: -1,
        ).timeout(const Duration(seconds: 6));
        thumbBytes = await thumbFile.readAsBytes();
      } catch (_) {}

      final fallbackRatio = (info?.width != null &&
              info?.height != null &&
              info!.height! > 0)
          ? ((info.orientation == 90 || info.orientation == 270)
              ? info.height! / info.width!
              : info.width! / info.height!)
          : 16 / 9;

      thumbBytes ??=
          await _generateFallbackVideoThumbnail(aspectRatio: fallbackRatio);
      final ratio =
          await _decodeAspectRatio(thumbBytes) ??
          double.parse(fallbackRatio.toStringAsFixed(3));
      final dominantColor = await _extractDominantColor(thumbBytes);

      if (!mounted || item.isCancelled || !_items.contains(item)) return;

      setState(() {
        item.imageBytes = thumbBytes!;
        item.aspectRatio = ratio;
        item.dominantColor = dominantColor;
        item.videoDurationSeconds = durationMs / 1000.0;
      });

      // Smart bypass: videos already <= 15 MB skip slow software transcoding
      // (fixes 1440p60 AV1 / multi-track OBS recordings stalling MediaCodec).
      if (shouldSkipVideoCompression(rawSize)) {
        final rawBytes = await rawFile.readAsBytes();
        if (!mounted || item.isCancelled || !_items.contains(item)) return;
        setState(() {
          item.videoBytes = rawBytes;
          item.progress = 1.0;
          item.isPrepared = true;
          item.status = UploadItemStatus.idle;
        });
        _enqueueAutoTag(item);
        return;
      }

      // Compress larger videos (> 15 MB) with stall watchdog + original fallback
      final compressedBytes = await _compressWithWatchdog(item, path);
      if (!mounted || item.isCancelled || !_items.contains(item)) return;

      Uint8List? finalBytes = compressedBytes;
      if ((finalBytes == null ||
              finalBytes.lengthInBytes > AppConstants.maxVideoFileSize) &&
          rawSize <= AppConstants.maxVideoFileSize) {
        finalBytes = await rawFile.readAsBytes();
      }

      if (finalBytes == null ||
          finalBytes.lengthInBytes > AppConstants.maxVideoFileSize) {
        _failVideoPrep(item, AppStrings.videoFileTooLarge);
        return;
      }

      setState(() {
        item.videoBytes = finalBytes;
        item.progress = 1.0;
        item.isPrepared = true;
        item.status = UploadItemStatus.idle;
      });
      _enqueueAutoTag(item);
    } catch (e) {
      if (!mounted || item.isCancelled || !_items.contains(item)) return;
      _failVideoPrep(item, AppStrings.processVideoFailed(e.toString()));
    }
  }

  Future<Uint8List?> _compressWithWatchdog(
    UploadDraftItem item,
    String path,
  ) async {
    final startedAt = DateTime.now();
    _lastPrepProgressAt = startedAt;
    _lastPrepProgressValue = 0.0;
    bool timedOut = false;

    final watchdog = Timer.periodic(const Duration(seconds: 2), (t) {
      if (item.isCancelled || !_items.contains(item)) {
        t.cancel();
        _safeCancelCompression();
        return;
      }
      final now = DateTime.now();
      final stalled = now.difference(_lastPrepProgressAt) >=
          AppConstants.videoCompressStallTimeout;
      final tooLong =
          now.difference(startedAt) >= AppConstants.videoCompressMaxDuration;
      if (stalled || tooLong) {
        timedOut = true;
        t.cancel();
        _safeCancelCompression();
      }
    });

    try {
      MediaInfo? compressed = await VideoCompress.compressVideo(
        path,
        quality: VideoQuality.MediumQuality,
        deleteOrigin: false,
        includeAudio: true,
      );
      if (timedOut || item.isCancelled || compressed?.file == null) {
        return null;
      }
      var bytes = await compressed!.file!.readAsBytes();
      if (bytes.lengthInBytes > AppConstants.maxVideoFileSize && !timedOut) {
        final fallback = await VideoCompress.compressVideo(
          path,
          quality: VideoQuality.LowQuality,
          deleteOrigin: false,
          includeAudio: true,
        );
        if (!timedOut && fallback?.file != null) {
          final lowBytes = await fallback!.file!.readAsBytes();
          if (lowBytes.lengthInBytes <= AppConstants.maxVideoFileSize) {
            bytes = lowBytes;
          }
        }
      }
      return bytes;
    } catch (_) {
      return null;
    } finally {
      watchdog.cancel();
    }
  }

  void _rejectOversizedVideo(UploadDraftItem item, String message) {
    if (!mounted) return;
    _removeItem(item);
    AppSnackBar.show(context, message, isError: true);
  }

  void _failVideoPrep(UploadDraftItem item, String message) {
    if (!mounted || !_items.contains(item)) return;
    setState(() {
      item.status = UploadItemStatus.failed;
      item.errorMessage = message;
      item.isPrepared = false;
      item.progress = 0.0;
    });
    AppSnackBar.show(context, message, isError: true);
  }

  void _cancelOrRemoveItem(UploadDraftItem item) {
    if (item.status == UploadItemStatus.uploading &&
        _activeUploadItem == item) {
      _activeUploadCancelToken?.cancel();
      return;
    }
    _removeItem(item);
  }

  void _removeItem(UploadDraftItem item) {
    final idx = _items.indexOf(item);
    if (idx == -1) return;

    item.isCancelled = true;
    item.tagGeneration++;
    _tagQueue.remove(item);
    _videoPrepQueue.remove(item);
    if (_currentPrepItem == item) {
      _safeCancelCompression();
    }

    setState(() {
      _items.removeAt(idx);
      if (_items.isEmpty) {
        _activeIndex = 0;
        _batchError = null;
        _showMissingTitleErrors = false;
      } else if (_activeIndex >= _items.length) {
        _activeIndex = _items.length - 1;
      } else if (idx < _activeIndex) {
        _activeIndex--;
      }
      _syncControllersToActive();
    });
    _jumpPageSafe(_activeIndex);
  }

  Future<void> _pickFromGallery() async {
    final remaining = AppConstants.maxBatchUploadCount - _items.length;
    if (remaining <= 0) {
      AppSnackBar.show(
        context,
        AppStrings.batchLimitReached(AppConstants.maxBatchUploadCount),
        isError: true,
      );
      return;
    }

    try {
      final picked = await _picker.pickMultipleMedia(
        maxWidth: 2560,
        maxHeight: 2560,
        imageQuality: 92,
        limit: remaining,
      );
      if (picked.isEmpty || !mounted) return;

      final toProcess = picked.take(remaining).toList();
      final addedPhotos = <UploadDraftItem>[];
      final addedVideos = <UploadDraftItem>[];

      for (final file in toProcess) {
        if (!mounted) return;
        final isVid = isVideoFilename(file.name, mimeType: file.mimeType);
        if (isVid) {
          // Immediately insert video draft so UploadScreen stays responsive
          addedVideos.add(_createPendingVideoItem(file));
        } else {
          try {
            final item = await _processPhotoFile(file);
            if (item != null) addedPhotos.add(item);
          } catch (e) {
            if (mounted) {
              AppSnackBar.show(
                context,
                AppStrings.pickPhotoFailed(e.toString()),
                isError: true,
              );
            }
          }
        }
      }

      final allAdded = [...addedPhotos, ...addedVideos];
      if (allAdded.isEmpty || !mounted) return;

      final firstNewIndex = _items.length;
      setState(() {
        _items.addAll(allAdded);
        _activeIndex = firstNewIndex;
        _syncControllersToActive();
      });
      _jumpPageSafe(firstNewIndex);

      if (_canAutoTag) {
        for (final photo in addedPhotos) {
          _enqueueAutoTag(photo);
        }
      }
      for (final video in addedVideos) {
        _enqueueVideoPreparation(video);
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppStrings.pickPhotoFailed(e.toString()),
          isError: true,
        );
      }
    }
  }

  Future<void> _capturePhoto() async {
    final remaining = AppConstants.maxBatchUploadCount - _items.length;
    if (remaining <= 0) {
      AppSnackBar.show(
        context,
        AppStrings.batchLimitReached(AppConstants.maxBatchUploadCount),
        isError: true,
      );
      return;
    }

    try {
      final image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 2560,
        maxHeight: 2560,
        imageQuality: 92,
      );
      if (image == null || !mounted) return;
      final item = await _processPhotoFile(image);
      if (item == null || !mounted) return;

      final idx = _items.length;
      setState(() {
        _items.add(item);
        _activeIndex = idx;
        _syncControllersToActive();
      });
      _jumpPageSafe(idx);
      _enqueueAutoTag(item);
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppStrings.pickPhotoFailed(e.toString()),
          isError: true,
        );
      }
    }
  }

  Future<void> _recordVideo() async {
    final remaining = AppConstants.maxBatchUploadCount - _items.length;
    if (remaining <= 0) {
      AppSnackBar.show(
        context,
        AppStrings.batchLimitReached(AppConstants.maxBatchUploadCount),
        isError: true,
      );
      return;
    }

    try {
      final video = await _picker.pickVideo(
        source: ImageSource.camera,
        maxDuration: const Duration(seconds: 30),
      );
      if (video == null || !mounted) return;

      final item = _createPendingVideoItem(video);
      final idx = _items.length;
      setState(() {
        _items.add(item);
        _activeIndex = idx;
        _syncControllersToActive();
      });
      _jumpPageSafe(idx);
      _enqueueVideoPreparation(item);
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppStrings.processVideoFailed(e.toString()),
          isError: true,
        );
      }
    }
  }

  Future<void> _cropActiveItem() async {
    if (_items.isEmpty || _isUploading) return;
    final item = _items[_activeIndex];
    if (item.isVideo) return;

    final path = item.originalPath;
    final ImageProvider imageProvider =
        (!kIsWeb && path != null && path.isNotEmpty && File(path).existsSync())
            ? FileImage(File(path))
            : MemoryImage(item.originalImageBytes);

    final accent = Theme.of(context).colorScheme.primary;
    final locale = Locale(ref.read(settingsProvider).languageCode);

    try {
      final cropped = await ImageCropService.cropImage(
        context: context,
        imageProvider: imageProvider,
        originalFileName: item.imageName,
        accentColor: accent,
        initialData: item.cropTransformations,
        locale: locale,
      );
      if (cropped == null || !mounted || !_items.contains(item)) return;

      if (cropped.bytes.lengthInBytes > AppConstants.maxPhotoFileSize) {
        if (mounted) {
          AppSnackBar.show(context, AppStrings.photoFileTooLarge, isError: true);
        }
        return;
      }

      final ratio = cropped.height > 0
          ? cropped.width / cropped.height
          : await _decodeAspectRatio(cropped.bytes);
      final dominantColor = await _extractDominantColor(cropped.bytes);
      if (!mounted || !_items.contains(item)) return;

      setState(() {
        item.imageBytes = cropped.bytes;
        item.imageName = cropped.fileName;
        item.cropTransformations = cropped.transformations;
        item.aspectRatio = ratio ?? item.aspectRatio;
        item.dominantColor = dominantColor;
        item.isCropped = true;
        item.suggestRegenTags = true;
      });
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppStrings.pickPhotoFailed(e.toString()),
          isError: true,
        );
      }
    }
  }

  void _addCustomTag(String raw) {
    if (_items.isEmpty) return;
    final cleaned = TaggingService.cleanTag(raw);
    final active = _items[_activeIndex];
    if (cleaned.isNotEmpty && !active.tags.contains(cleaned)) {
      setState(() => active.tags.add(cleaned));
    }
    _tagInputController.clear();
    _tagFocusNode.requestFocus();
  }

  void _copyTagsFromLatestPin() {
    if (_items.isEmpty) return;
    List<String> sourceTags = ref.read(settingsProvider).latestUploadedTags;
    if (sourceTags.isEmpty) {
      final currentUserId = ref.read(authProvider).user?.id;
      for (final p in ref.read(pinsProvider).pins) {
        if (p.userId == currentUserId && p.tags.isNotEmpty) {
          sourceTags = p.tagList;
          break;
        }
      }
    }

    if (sourceTags.isEmpty) {
      AppSnackBar.show(context, AppStrings.noPreviousTagsFound);
      return;
    }

    final active = _items[_activeIndex];
    setState(() {
      for (final t in sourceTags) {
        final cleaned = TaggingService.cleanTag(t);
        if (cleaned.isNotEmpty && !active.tags.contains(cleaned)) {
          active.tags.add(cleaned);
        }
      }
    });
    AppSnackBar.show(
      context,
      AppStrings.copiedTagsFromLatestPin(sourceTags.length),
    );
  }

  Future<void> _confirmDiscardAndPop() async {
    if (_items.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    final confirmed = await AppConfirmDialog.show(
      context,
      title: _items.length == 1
          ? AppStrings.discardDraftTitle
          : AppStrings.discardDraftCountTitle(_items.length),
      message: AppStrings.discardDraftMessage,
      confirmLabel: AppStrings.discard,
      isDestructive: true,
    );
    if (confirmed && mounted) {
      _activeUploadCancelToken?.cancel();
      for (final it in _items) {
        it.isCancelled = true;
      }
      _videoPrepQueue.clear();
      _tagQueue.clear();
      _safeCancelCompression();
      Navigator.of(context).pop();
    }
  }

  Future<void> _handleUpload() async {
    if (_items.isEmpty || _isUploading) return;
    _onTextChanged();

    final missingIdx = findFirstMissingTitleIndex(_items);
    if (missingIdx != -1) {
      setState(() => _showMissingTitleErrors = true);
      if (missingIdx != _activeIndex) {
        _selectIndex(missingIdx);
      }
      _titleFocusNode.requestFocus();
      AppSnackBar.show(
        context,
        _items.length == 1
            ? AppStrings.enterTitlePrompt
            : AppStrings.photoMissingTitle(missingIdx + 1),
        isError: true,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    _tagQueue.clear();

    setState(() {
      _isUploading = true;
      _showMissingTitleErrors = false;
      _batchError = null;
      _uploadStep = 0;
      _uploadTotal = _items.length;
      for (final it in _items) {
        if (it.status != UploadItemStatus.preparing) {
          it.status = UploadItemStatus.idle;
          it.progress = 0.0;
        }
      }
    });

    final succeeded = <UploadDraftItem>[];
    final uploadedTagLists = <List<String>>[];
    int attempt = 0;
    bool failed = false;
    bool cancelled = false;

    for (final item in List<UploadDraftItem>.from(_items)) {
      if (item.isCancelled || !_items.contains(item)) continue;

      // Wait cleanly if this specific video is still finishing preparation
      while (item.status == UploadItemStatus.preparing &&
          !item.isCancelled &&
          _items.contains(item) &&
          mounted) {
        await Future.delayed(const Duration(milliseconds: 120));
      }
      if (!mounted) return;
      if (item.isCancelled || !_items.contains(item)) continue;
      if (!item.isPrepared || item.status == UploadItemStatus.failed) {
        failed = true;
        break;
      }

      attempt++;
      final cancelToken = dio_pkg.CancelToken();
      _activeUploadCancelToken = cancelToken;
      _activeUploadItem = item;

      setState(() {
        _uploadStep = attempt;
        item.status = UploadItemStatus.uploading;
        item.progress = 0.0;
      });

      final createdPin = await ref.read(pinsProvider.notifier).uploadPin(
            title: item.title,
            description: item.description,
            imageBytes: item.imageBytes,
            filename: item.imageName,
            aspectRatio: item.aspectRatio,
            dominantColor: item.dominantColor,
            mediaType: item.isVideo ? 'video' : 'image',
            videoBytes: item.isVideo ? item.videoBytes : null,
            videoFilename: item.videoName ?? 'video.mp4',
            tags: item.tags.join(', '),
            cancelToken: cancelToken,
            onProgress: (fraction) {
              if (!mounted || !_items.contains(item)) return;
              if ((item.progress - fraction).abs() >= 0.01 || fraction >= 1.0) {
                setState(() => item.progress = fraction);
              }
            },
          );

      _activeUploadCancelToken = null;
      _activeUploadItem = null;
      if (!mounted) return;

      if (cancelToken.isCancelled) {
        setState(() {
          item.status = UploadItemStatus.idle;
          item.progress = 0.0;
        });
        cancelled = true;
        break;
      }

      if (createdPin != null) {
        setState(() {
          item.status = UploadItemStatus.succeeded;
          item.progress = 1.0;
        });
        succeeded.add(item);
        if (item.tags.isNotEmpty) {
          uploadedTagLists.add(List<String>.from(item.tags));
        }

        ImageMemoryCache.instance.put(createdPin.id, item.imageBytes);
        ImageMemoryCache.instance.put(createdPin.thumbnailUrl, item.imageBytes);
        ImageMemoryCache.instance.put(createdPin.originalUrl, item.imageBytes);
        if (item.aspectRatio != null && item.aspectRatio! > 0) {
          ImageMemoryCache.instance
              .putAspectRatio(createdPin.id, item.aspectRatio!);
        }
      } else {
        item.status = UploadItemStatus.failed;
        item.progress = 0.0;
        item.errorMessage =
            ref.read(pinsProvider).errorMessage ?? AppStrings.uploadFailed;
        failed = true;
        break;
      }
    }

    if (uploadedTagLists.isNotEmpty) {
      final aggregated = aggregateBatchRecentTags(uploadedTagLists);
      if (aggregated.isNotEmpty) {
        await ref
            .read(settingsProvider.notifier)
            .saveLatestUploadedTags(aggregated);
      }
    }

    if (!kIsWeb && succeeded.any((it) => it.isVideo)) {
      _safeDeleteVideoCache();
    }

    if (!mounted) return;

    if (cancelled) {
      setState(() {
        _items.removeWhere((it) => succeeded.contains(it));
        if (_activeIndex >= _items.length) {
          _activeIndex = (_items.length - 1).clamp(0, _items.length);
        }
        _isUploading = false;
        _syncControllersToActive();
      });
      _jumpPageSafe(_activeIndex);
      return;
    }

    if (failed) {
      setState(() {
        _items.removeWhere((it) => succeeded.contains(it));
        final failIdx =
            _items.indexWhere((it) => it.status == UploadItemStatus.failed);
        _activeIndex = failIdx >= 0 ? failIdx : 0;
        _isUploading = false;
        _batchError = _items.length == 1 && _uploadTotal == 1
            ? (_items.first.errorMessage ?? AppStrings.uploadFailed)
            : AppStrings.partialUploadSummary(
                succeeded.length,
                _uploadTotal,
                succeeded.length + 1,
              );
        _syncControllersToActive();
      });
      _jumpPageSafe(_activeIndex);
      return;
    }

    final count = succeeded.length;
    final hasSingleVideo = count == 1 && succeeded.first.isVideo;
    setState(() => _isUploading = false);
    Navigator.of(context).pop();
    AppSnackBar.show(
      context,
      count == 1
          ? (hasSingleVideo
              ? AppStrings.videoUploadedSuccess
              : AppStrings.pinUploadedSuccess)
          : AppStrings.pinsUploadedSuccess(count),
      isSuccess: true,
    );
  }

  String _formatDuration(double seconds) {
    final sec = seconds.round();
    final min = sec ~/ 60;
    final rem = sec % 60;
    return '$min:${rem.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = Theme.of(context).colorScheme.primary;
    final topInset =
        MediaQuery.paddingOf(context).top + AppDimensions.appBarHeight;
    final hasItems = _items.isNotEmpty;
    final isBatch = _items.length > 1;
    final activeItem = hasItems ? _items[_activeIndex] : null;
    final workerSupportsAi =
        ref.watch(serverConfigProvider).capabilities.supportsAiTagging;

    final showStatusPill = activeItem != null &&
        (isBatch ||
            activeItem.isVideo ||
            activeItem.isCropped ||
            activeItem.isTagging);

    final postLabel = _isUploading
        ? '$_uploadStep / $_uploadTotal'
        : (isBatch ? AppStrings.postCount(_items.length) : AppStrings.post);

    return PopScope(
      canPop: !hasItems,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscardAndPop();
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: GlassAppBar(
          title: Text(
            !hasItems
                ? AppStrings.createPin
                : (isBatch
                    ? AppStrings.createPinsCount(_items.length)
                    : (activeItem!.isVideo
                        ? AppStrings.createVideoPin
                        : AppStrings.createPin)),
          ),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: _confirmDiscardAndPop,
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: AppButton.primary(
                label: postLabel,
                size: AppButtonSize.small,
                pill: true,
                isLoading: _isUploading,
                onPressed: (hasItems && !_isUploading) ? _handleUpload : null,
              ),
            ),
          ],
        ),
        body: PatternBackground(
          child: !hasItems
              ? _buildEmptyState(isDark, topInset)
              : SingleChildScrollView(
                  controller: _scrollController,
                  padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 36),
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_batchError != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppPalette.negative(isDark)
                                .withValues(alpha: 0.14),
                            borderRadius: AppDimensions.inputBorderRadius,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 18,
                                color: AppPalette.negative(isDark),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _batchError!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppPalette.textPrimary(isDark),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Hero swipeable preview stage (always interactive!)
                      SizedBox(
                        height: 310,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppPalette.card(isDark),
                            borderRadius: AppDimensions.cardBorderRadius,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              PageView.builder(
                                controller: _pageController,
                                itemCount: _items.length,
                                onPageChanged: (i) {
                                  if (i == _activeIndex) return;
                                  _onTextChanged();
                                  setState(() {
                                    _activeIndex = i;
                                    _syncControllersToActive();
                                  });
                                },
                                itemBuilder: (_, i) {
                                  final it = _items[i];
                                  final showWheel =
                                      it.status == UploadItemStatus.preparing ||
                                      it.status == UploadItemStatus.uploading;
                                  return Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      if (it.imageBytes.isNotEmpty)
                                        Image.memory(
                                          it.imageBytes,
                                          cacheWidth: 960,
                                          fit: BoxFit.contain,
                                          gaplessPlayback: true,
                                        )
                                      else
                                        Container(
                                          color: AppPalette.raised(isDark),
                                          child: Center(
                                            child: Icon(
                                              Icons.videocam_rounded,
                                              size: 40,
                                              color: AppPalette.textMuted(isDark),
                                            ),
                                          ),
                                        ),
                                      if (showWheel)
                                        Center(
                                          child: TelegramRadialProgress(
                                            progress: it.progress,
                                            size: 56,
                                            strokeWidth: 2.8,
                                            onCancel: () =>
                                                _cancelOrRemoveItem(it),
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),

                              // Top-right frosted GlassActionPill (Crop + Remove)
                              if (activeItem != null)
                                Positioned(
                                  top: 12,
                                  right: 12,
                                  child: GlassActionPill(
                                    children: [
                                      if (!activeItem.isVideo &&
                                          ImageCropService.isSupported &&
                                          !_isUploading)
                                        IconButton(
                                          icon: const Icon(Icons.crop_rounded),
                                          tooltip: AppStrings.crop,
                                          visualDensity: VisualDensity.compact,
                                          onPressed: _cropActiveItem,
                                        ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                        ),
                                        tooltip: AppStrings.delete,
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () =>
                                            _cancelOrRemoveItem(activeItem),
                                      ),
                                    ],
                                  ),
                                ),

                              // Bottom-left status pill (only rendered when non-empty)
                              if (showStatusPill)
                                Positioned(
                                  left: 12,
                                  bottom: 12,
                                  child: GlassSurface(
                                    borderRadius: BorderRadius.circular(999),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    showShadow: true,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (isBatch)
                                          Text(
                                            '${_activeIndex + 1} / ${_items.length}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppPalette.textPrimary(
                                                isDark,
                                              ),
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        if (activeItem.isVideo) ...[
                                          if (isBatch) const SizedBox(width: 8),
                                          Icon(
                                            Icons.videocam_rounded,
                                            size: 14,
                                            color:
                                                AppPalette.textPrimary(isDark),
                                          ),
                                          if (activeItem.videoDurationSeconds >
                                              0) ...[
                                            const SizedBox(width: 4),
                                            Text(
                                              _formatDuration(
                                                activeItem.videoDurationSeconds,
                                              ),
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppPalette.textPrimary(
                                                  isDark,
                                                ),
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ],
                                        if (activeItem.isCropped) ...[
                                          if (isBatch || activeItem.isVideo)
                                            const SizedBox(width: 8),
                                          Icon(
                                            Icons.crop_rounded,
                                            size: 13,
                                            color: accent,
                                          ),
                                        ],
                                        if (activeItem.isTagging) ...[
                                          if (isBatch ||
                                              activeItem.isVideo ||
                                              activeItem.isCropped)
                                            const SizedBox(width: 8),
                                          SizedBox(
                                            width: 11,
                                            height: 11,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 1.8,
                                              valueColor:
                                                  AlwaysStoppedAnimation(accent),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Horizontal filmstrip + trailing add tile (always clickable!)
                      SizedBox(
                        height: 68,
                        child: ListView.separated(
                          controller: _filmstripController,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: _items.length + 1,
                          separatorBuilder: (_, _) => const SizedBox(width: 6),
                          itemBuilder: (_, i) {
                            if (i == _items.length) {
                              return Center(
                                child: GestureDetector(
                                  onTap: _pickFromGallery,
                                  child: Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      color: AppPalette.raised(isDark),
                                      borderRadius:
                                          AppDimensions.pinBorderRadius,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.add_rounded,
                                          size: 22,
                                          color:
                                              AppPalette.textSecondary(isDark),
                                        ),
                                        Text(
                                          '${_items.length}/${AppConstants.maxBatchUploadCount}',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: AppPalette.textMuted(isDark),
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }

                            final it = _items[i];
                            final selected = i == _activeIndex;
                            final isWorking =
                                it.status == UploadItemStatus.preparing ||
                                it.status == UploadItemStatus.uploading;
                            return GestureDetector(
                              onTap: () => _selectIndex(i),
                              child: SizedBox(
                                width: 68,
                                height: 68,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // Outer concentric selection ring scales UP
                                    // without shrinking or clipping the thumbnail.
                                    AnimatedOpacity(
                                      duration: AppMotion.fast,
                                      curve: AppMotion.curve,
                                      opacity: selected ? 1.0 : 0.0,
                                      child: AnimatedScale(
                                        duration: AppMotion.fast,
                                        curve: AppMotion.curve,
                                        scale: selected ? 1.0 : 0.90,
                                        child: Container(
                                          width: 68,
                                          height: 68,
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: Border.all(
                                              color: accent,
                                              width: 2.0,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 60,
                                      height: 60,
                                      child: ClipRRect(
                                        borderRadius:
                                            AppDimensions.pinBorderRadius,
                                        child: ColoredBox(
                                          color: AppPalette.raised(isDark),
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              if (it.imageBytes.isNotEmpty)
                                                Image.memory(
                                                  it.imageBytes,
                                                  cacheWidth: 160,
                                                  fit: BoxFit.cover,
                                                  gaplessPlayback: true,
                                                )
                                              else
                                                Icon(
                                                  Icons.videocam_rounded,
                                                  size: 20,
                                                  color: AppPalette.textMuted(
                                                    isDark,
                                                  ),
                                                ),
                                              if (isWorking)
                                                Center(
                                                  child: TelegramRadialProgress(
                                                    progress: it.progress,
                                                    size: 28,
                                                    strokeWidth: 2.0,
                                                  ),
                                                ),
                                              if (it.isVideo)
                                                const Positioned(
                                                  left: 4,
                                                  bottom: 4,
                                                  child: Icon(
                                                    Icons.videocam_rounded,
                                                    size: 13,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              if (it.isCropped)
                                                Positioned(
                                                  left: 4,
                                                  top: 4,
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.all(2),
                                                    decoration: BoxDecoration(
                                                      color: Colors.black
                                                          .withValues(
                                                        alpha: 0.6,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        4,
                                                      ),
                                                    ),
                                                    child: const Icon(
                                                      Icons.crop_rounded,
                                                      size: 10,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                              if (!isWorking && it.isTagging)
                                                Positioned(
                                                  right: 4,
                                                  top: 4,
                                                  child: Container(
                                                    width: 14,
                                                    height: 14,
                                                    padding:
                                                        const EdgeInsets.all(
                                                      2.5,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.black
                                                          .withValues(
                                                        alpha: 0.6,
                                                      ),
                                                      shape: BoxShape.circle,
                                                    ),
                                                    child:
                                                        const CircularProgressIndicator(
                                                      strokeWidth: 1.5,
                                                      valueColor:
                                                          AlwaysStoppedAnimation(
                                                        Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                )
                                              else if (!isWorking &&
                                                  it.status ==
                                                      UploadItemStatus
                                                          .succeeded)
                                                Positioned(
                                                  right: 4,
                                                  top: 4,
                                                  child: Container(
                                                    width: 10,
                                                    height: 10,
                                                    decoration: BoxDecoration(
                                                      color:
                                                          AppPalette.positive(
                                                        isDark,
                                                      ),
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                )
                                              else if (!isWorking &&
                                                  it.status ==
                                                      UploadItemStatus.failed)
                                                Positioned(
                                                  right: 4,
                                                  top: 4,
                                                  child: Container(
                                                    width: 10,
                                                    height: 10,
                                                    decoration: BoxDecoration(
                                                      color:
                                                          AppPalette.negative(
                                                        isDark,
                                                      ),
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                )
                                              else if (!isWorking &&
                                                  _showMissingTitleErrors &&
                                                  it.title.trim().isEmpty)
                                                Positioned(
                                                  right: 4,
                                                  top: 4,
                                                  child: Container(
                                                    width: 10,
                                                    height: 10,
                                                    decoration: BoxDecoration(
                                                      color: AppPalette.warning(
                                                        isDark,
                                                      ),
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Clean metadata fields (editable even while video prepares!)
                      TextFormField(
                        controller: _titleController,
                        focusNode: _titleFocusNode,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: AppStrings.pinTitleLabel,
                          hintText: AppStrings.pinTitleHint,
                          errorText: (_showMissingTitleErrors &&
                                  activeItem != null &&
                                  activeItem.title.trim().isEmpty)
                              ? AppStrings.enterTitlePrompt
                              : null,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _descriptionController,
                        maxLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: AppStrings.pinDescriptionLabel,
                          hintText: AppStrings.pinDescriptionHint,
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Clean Tags header (only Regenerate + Copy recent)
                      Row(
                        children: [
                          Text(
                            AppStrings.pinTagsLabel,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppPalette.textPrimary(isDark),
                            ),
                          ),
                          const Spacer(),
                          if (workerSupportsAi &&
                              activeItem != null &&
                              !activeItem.isVideo)
                            IconButton(
                              onPressed: () => _enqueueAutoTag(
                                activeItem,
                                force: true,
                              ),
                              icon: Icon(
                                Icons.refresh_rounded,
                                size: 18,
                                color: activeItem.suggestRegenTags
                                    ? accent
                                    : AppPalette.textSecondary(isDark),
                              ),
                              tooltip: AppStrings.regenerateTags,
                              visualDensity: VisualDensity.compact,
                            ),
                          TextButton(
                            onPressed: _copyTagsFromLatestPin,
                            style: TextButton.styleFrom(
                              foregroundColor: AppPalette.textSecondary(isDark),
                              visualDensity: VisualDensity.compact,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            child: Text(
                              AppStrings.copyRecent,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      if (activeItem != null &&
                          (activeItem.tags.isNotEmpty ||
                              activeItem.isTagging)) ...[
                        Wrap(
                          spacing: AppDimensions.tagSpacing,
                          runSpacing: AppDimensions.tagRunSpacing,
                          children: [
                            for (final tag in activeItem.tags)
                              AppTagChip(
                                label: tag,
                                onRemove: () => setState(
                                  () => activeItem.tags.remove(tag),
                                ),
                              ),
                            if (activeItem.isTagging)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: AppDimensions.chipBorderRadius,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation(accent),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      AppStrings.generatingTags,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: accent,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],

                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _tagInputController,
                              focusNode: _tagFocusNode,
                              textInputAction: TextInputAction.done,
                              decoration: InputDecoration(
                                hintText: AppStrings.pinTagsHint,
                                isDense: true,
                                prefixIcon: Icon(
                                  Icons.tag_rounded,
                                  size: 18,
                                  color: accent,
                                ),
                              ),
                              onFieldSubmitted: _addCustomTag,
                            ),
                          ),
                          const SizedBox(width: 8),
                          AppButton.secondary(
                            label: AppStrings.add,
                            icon: Icons.add_rounded,
                            onPressed: () =>
                                _addCustomTag(_tagInputController.text),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      AppButton.primary(
                        label: _isUploading
                            ? AppStrings.uploadingProgress(
                                _uploadStep,
                                _uploadTotal,
                              )
                            : (isBatch
                                ? AppStrings.uploadPinsCount(_items.length)
                                : (activeItem!.isVideo
                                    ? AppStrings.uploadVideoPin
                                    : AppStrings.uploadPinButton)),
                        size: AppButtonSize.large,
                        pill: true,
                        expanded: true,
                        isLoading: _isUploading,
                        onPressed: _isUploading ? null : _handleUpload,
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark, double topInset) {
    return Padding(
      padding: EdgeInsets.fromLTRB(24, topInset + 32, 24, 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppPalette.card(isDark),
              borderRadius: AppDimensions.cardBorderRadiusExtraLarge,
            ),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppPalette.raised(isDark),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.photo_library_outlined,
                    size: 26,
                    color: AppPalette.textPrimary(isDark),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  AppStrings.addMedia,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: AppPalette.textPrimary(isDark),
                  ),
                ),
                const SizedBox(height: 20),
                AppButton.primary(
                  label: AppStrings.openGallery,
                  icon: Icons.photo_library_outlined,
                  expanded: true,
                  pill: true,
                  onPressed: _pickFromGallery,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: AppButton.secondary(
                        label: AppStrings.camera,
                        icon: Icons.camera_alt_outlined,
                        expanded: true,
                        onPressed: _capturePhoto,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppButton.secondary(
                        label: AppStrings.video,
                        icon: Icons.videocam_outlined,
                        expanded: true,
                        onPressed: _recordVideo,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
