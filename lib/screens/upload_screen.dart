import 'dart:async';
import 'dart:ui' as ui;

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
import '../providers/auth_provider.dart';
import '../providers/pins_provider.dart';
import '../providers/server_config_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/theme_provider.dart';
import '../services/tagging_service.dart';
import '../widgets/pattern_background.dart';
import '../widgets/ui/app_button.dart';
import '../widgets/ui/app_controls.dart';
import '../widgets/ui/app_modal_sheet.dart';
import '../widgets/ui/glass_surface.dart';

class UploadScreen extends ConsumerStatefulWidget {
  const UploadScreen({super.key});

  @override
  ConsumerState<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends ConsumerState<UploadScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _tagInputController = TextEditingController();
  final _tagFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();

  // Media state
  bool _isVideo = false;
  Uint8List? _imageBytes; // Thumbnail or full image
  String? _imageName;
  Uint8List? _videoBytes; // Compressed video bytes
  String? _videoName;
  double? _mediaAspectRatio;
  String? _dominantColor;
  double _videoDurationSeconds = 0.0;

  // Tagging state
  final List<String> _tags = [];
  bool _isTaggingLoading = false;

  // Processing state
  bool _isCompressing = false;
  double _compressionProgress = 0.0;
  bool _isUploading = false;
  Subscription? _compressionSubscription;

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
      final Map<int, int> colorCounts = {};
      int totalR = 0, totalG = 0, totalB = 0, totalCount = 0;

      for (int i = 0; i < bytes.length; i += 4) {
        final r = bytes[i];
        final g = bytes[i + 1];
        final b = bytes[i + 2];
        final a = bytes[i + 3];

        if (a < 128) continue;
        if (r > 245 && g > 245 && b > 245) continue; // Skip near white
        if (r < 15 && g < 15 && b < 15) continue;     // Skip near black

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
        final bestKey = colorCounts.entries.reduce((a, b) => a.value > b.value ? a : b).key;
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

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _compressionSubscription = VideoCompress.compressProgress$.subscribe((progress) {
        if (mounted) {
          setState(() {
            _compressionProgress = progress / 100.0;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    if (!kIsWeb) {
      _compressionSubscription?.unsubscribe();
      VideoCompress.cancelCompression();
      VideoCompress.deleteAllCache();
    }
    _titleController.dispose();
    _descriptionController.dispose();
    _tagInputController.dispose();
    _tagFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _fetchAutoTags(Uint8List mediaBytes) async {
    if (mediaBytes.isEmpty) return;
    if (!ref.read(serverConfigProvider).capabilities.supportsAiTagging) return;
    setState(() {
      _isTaggingLoading = true;
    });

    try {
      final generated = await TaggingService.generateTags(mediaBytes);
      if (mounted && generated.isNotEmpty) {
        setState(() {
          for (final tag in generated) {
            if (!_tags.contains(tag)) {
              _tags.add(tag);
            }
          }
        });
        _scrollToBottom();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isTaggingLoading = false;
        });
      }
    }
  }

  void _addCustomTag(String raw) {
    final cleaned = TaggingService.cleanTag(raw);
    if (cleaned.isNotEmpty && !_tags.contains(cleaned)) {
      setState(() {
        _tags.add(cleaned);
      });
      _scrollToBottom();
    }
    _tagInputController.clear();
    _tagFocusNode.requestFocus();
  }

  void _removeTag(String tag) {
    setState(() {
      _tags.remove(tag);
    });
  }

  void _copyTagsFromLatestPin() {
    List<String> sourceTags = ref.read(settingsProvider).latestUploadedTags;
    // Fallback: look at the user's pins in pinsProvider if secure storage hasn't recorded one yet
    if (sourceTags.isEmpty) {
      final currentUserId = ref.read(authProvider).user?.id;
      final pins = ref.read(pinsProvider).pins;
      for (final p in pins) {
        if (p.userId == currentUserId && p.tags.isNotEmpty) {
          sourceTags = p.tagList;
          break;
        }
      }
    }

    if (sourceTags.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.noPreviousTagsFound),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      for (final t in sourceTags) {
        final cleaned = TaggingService.cleanTag(t);
        if (cleaned.isNotEmpty && !_tags.contains(cleaned)) {
          _tags.add(cleaned);
        }
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.copiedTagsFromLatestPin(sourceTags.length)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final image = await _picker.pickImage(
        source: source,
        maxWidth: 2560,
        maxHeight: 2560,
        imageQuality: 92,
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        final decoded = await decodeImageFromList(bytes);
        final double ratio;
        try {
          ratio = double.parse((decoded.width / decoded.height).toStringAsFixed(3));
        } finally {
          decoded.dispose();
        }
        final dominantColor = await _extractDominantColor(bytes);

        setState(() {
          _isVideo = false;
          _imageBytes = bytes;
          _imageName = image.name;
          _videoBytes = null;
          _videoName = null;
          _videoDurationSeconds = 0.0;
          _mediaAspectRatio = ratio;
          _dominantColor = dominantColor;
        });

        // Trigger AI auto-tagging only if enabled in Settings
        if (ref.read(settingsProvider).isAutoTaggingEnabled) {
          _fetchAutoTags(bytes);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.pickPhotoFailed(e.toString()))),
        );
      }
    }
  }

  Future<Uint8List> _generateWebThumbnail({double aspectRatio = 16 / 9}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const width = 720.0;
    final height = width / (aspectRatio > 0 ? aspectRatio : 1.77);

    // Dark sleek gradient background
    final paint = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(width, height),
        [const Color(0xFF1E1E2E), const Color(0xFF11111B)],
      );
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), paint);

    // Center play button
    final center = Offset(width / 2, height / 2);
    final circlePaint = Paint()..color = const Color(0xFFE60023).withValues(alpha: 0.9);
    canvas.drawCircle(center, 44, circlePaint);

    final path = Path();
    path.moveTo(center.dx - 10, center.dy - 16);
    path.lineTo(center.dx + 18, center.dy);
    path.lineTo(center.dx - 10, center.dy + 16);
    path.close();
    canvas.drawPath(path, Paint()..color = Colors.white);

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

  Future<void> _pickVideo(ImageSource source) async {
    try {
      final video = await _picker.pickVideo(
        source: source,
        maxDuration: const Duration(seconds: 30),
      );

      if (video == null) return;

      if (kIsWeb) {
        // Web pipeline: validate duration and aspect ratio via VideoPlayerController
        final controller = VideoPlayerController.networkUrl(Uri.parse(video.path));
        await controller.initialize();
        final durationMs = controller.value.duration.inMilliseconds;

        if (durationMs > 30500) {
          final durationSec = (durationMs / 1000).toStringAsFixed(1);
          controller.dispose();
          HapticFeedback.heavyImpact();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: Colors.redAccent,
                content: Text(
                  AppStrings.videoDurationLimitExceeded(durationSec),
                ),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          return;
        }

        final ratio = double.parse((controller.value.aspectRatio > 0 ? controller.value.aspectRatio : 16 / 9).toStringAsFixed(3));
        final durationSec = durationMs / 1000.0;
        controller.dispose();

        final vidBytes = await video.readAsBytes();

        // Web failsafe: reject if raw file exceeds 30 MB limit
        if (vidBytes.lengthInBytes > AppConstants.maxVideoFileSize) {
          HapticFeedback.heavyImpact();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: Colors.redAccent,
                content: Text(AppStrings.videoFileTooLarge),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          return;
        }

        final thumbBytes = await _generateWebThumbnail(aspectRatio: ratio);
        final dominantColor = await _extractDominantColor(thumbBytes);

        if (mounted) {
          setState(() {
            _isVideo = true;
            _imageBytes = thumbBytes;
            _imageName = 'thumb_${DateTime.now().millisecondsSinceEpoch}.png';
            _videoBytes = vidBytes;
            _videoName = video.name.endsWith('.mp4') ? video.name : '${video.name}.mp4';
            _mediaAspectRatio = ratio;
            _dominantColor = dominantColor;
            _videoDurationSeconds = durationSec;
            _isCompressing = false;
          });

          // Trigger AI auto-tagging on thumbnail only if enabled in Settings
          if (ref.read(settingsProvider).isAutoTaggingEnabled) {
            _fetchAutoTags(thumbBytes);
          }
        }
        return;
      }

      // Native Mobile pipeline (Android / iOS):
      // 1. Check video duration on the client
      final info = await VideoCompress.getMediaInfo(video.path);
      final durationMs = info.duration ?? 0;

      if (durationMs > 30500) {
        // Video exceeds 30 seconds
        final durationSec = (durationMs / 1000).toStringAsFixed(1);
        HapticFeedback.heavyImpact();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: Colors.redAccent,
              content: Text(
                AppStrings.videoDurationLimitExceeded(durationSec),
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }

      setState(() {
        _isCompressing = true;
        _compressionProgress = 0.0;
      });

      // 2. Compress video to MediumQuality (720p H.264)
      MediaInfo? compressed = await VideoCompress.compressVideo(
        video.path,
        quality: VideoQuality.MediumQuality,
        deleteOrigin: false,
        includeAudio: true,
      );

      if (compressed == null || compressed.file == null) {
        throw Exception('Video compression failed');
      }

      Uint8List vidBytes = await compressed.file!.readAsBytes();

      // Mobile failsafe: if still > 30 MB, attempt LowQuality fallback
      if (vidBytes.lengthInBytes > AppConstants.maxVideoFileSize) {
        final fallbackCompressed = await VideoCompress.compressVideo(
          video.path,
          quality: VideoQuality.LowQuality,
          deleteOrigin: false,
          includeAudio: true,
        );
        if (fallbackCompressed?.file != null) {
          final fallbackBytes = await fallbackCompressed!.file!.readAsBytes();
          if (fallbackBytes.lengthInBytes <= AppConstants.maxVideoFileSize) {
            compressed = fallbackCompressed;
            vidBytes = fallbackBytes;
          }
        }
      }

      if (vidBytes.lengthInBytes > AppConstants.maxVideoFileSize) {
        HapticFeedback.heavyImpact();
        if (mounted) {
          setState(() {
            _isCompressing = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: Colors.redAccent,
              content: Text(AppStrings.videoFileTooLarge),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }

      // 3. Generate thumbnail using video_compress.getFileThumbnail()
      final thumbnailFile = await VideoCompress.getFileThumbnail(
        video.path,
        quality: 85,
        position: -1,
      );

      final thumbBytes = await thumbnailFile.readAsBytes();
      final dominantColor = await _extractDominantColor(thumbBytes);

      double ratio = 1.0;
      try {
        final decodedThumb = await decodeImageFromList(thumbBytes);
        try {
          if (decodedThumb.height > 0) {
            ratio = decodedThumb.width / decodedThumb.height;
          }
        } finally {
          decodedThumb.dispose();
        }
      } catch (_) {
        final isRotated = (info.orientation == 90 || info.orientation == 270);
        if (compressed.width != null &&
            compressed.height != null &&
            compressed.height! > 0) {
          ratio = isRotated
              ? compressed.height! / compressed.width!
              : compressed.width! / compressed.height!;
        } else if (info.width != null && info.height != null && info.height! > 0) {
          ratio = isRotated
              ? info.height! / info.width!
              : info.width! / info.height!;
        }
      }
      final roundedRatio = double.parse(ratio.toStringAsFixed(3));

      final durationSec = (compressed.duration ?? durationMs) / 1000.0;

      if (mounted) {
        setState(() {
          _isVideo = true;
          _imageBytes = thumbBytes;
          _imageName = 'thumb_${DateTime.now().millisecondsSinceEpoch}.jpg';
          _videoBytes = vidBytes;
          _videoName = video.name.endsWith('.mp4') ? video.name : '${video.name}.mp4';
          _mediaAspectRatio = roundedRatio;
          _dominantColor = dominantColor;
          _videoDurationSeconds = durationSec;
          _isCompressing = false;
        });

        // Trigger AI auto-tagging on thumbnail only if enabled in Settings
        if (ref.read(settingsProvider).isAutoTaggingEnabled) {
          _fetchAutoTags(thumbBytes);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCompressing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text(AppStrings.processVideoFailed(e.toString())),
          ),
        );
      }
    }
  }

  void _showMediaSourceDialog() {
    AppModalSheet.show<void>(
      context,
      builder: (ctx) => AppModalSheet(
        title: AppStrings.selectMedia,
        icon: Icons.add_photo_alternate_outlined,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, size: 20),
              title: Text(AppStrings.photoFromGallery),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined, size: 20),
              title: Text(AppStrings.takePhoto),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickImage(ImageSource.camera);
              },
            ),
            const Divider(indent: 16, endIndent: 16, height: 1),
            ListTile(
              leading: const Icon(Icons.video_library_outlined, size: 20),
              title: Text(AppStrings.videoFromGallery),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickVideo(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined, size: 20),
              title: Text(AppStrings.recordVideo),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickVideo(ImageSource.camera);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _handleUpload() async {
    if (_imageBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.selectMediaPrompt)),
      );
      return;
    }

    if (_isVideo && (_videoBytes == null || _videoBytes!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.videoNotReady)),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _isUploading = true;
    });

    final createdPin = await ref.read(pinsProvider.notifier).uploadPin(
          title: _titleController.text,
          description: _descriptionController.text,
          imageBytes: _imageBytes!,
          filename: _imageName ?? (_isVideo ? 'thumbnail.jpg' : 'image.jpg'),
          aspectRatio: _mediaAspectRatio,
          dominantColor: _dominantColor,
          mediaType: _isVideo ? 'video' : 'image',
          videoBytes: _isVideo ? _videoBytes : null,
          videoFilename: _videoName ?? 'video.mp4',
          tags: _tags.join(', '),
        );

    if (mounted) {
      setState(() {
        _isUploading = false;
      });

      if (createdPin != null) {
        // Save tags as latest uploaded tags for future quick copy
        if (_tags.isNotEmpty) {
          ref.read(settingsProvider.notifier).saveLatestUploadedTags(_tags);
        }

        // Pre-populate in-memory cache with the thumbnail bytes so it renders instantly
        ImageMemoryCache.instance.put(createdPin.id, _imageBytes!);
        ImageMemoryCache.instance.put(createdPin.thumbnailUrl, _imageBytes!);
        ImageMemoryCache.instance.put(createdPin.originalUrl, _imageBytes!);
        if (_mediaAspectRatio != null && _mediaAspectRatio! > 0) {
          ImageMemoryCache.instance.putAspectRatio(createdPin.id, _mediaAspectRatio!);
        }

        // Clean temporary video compression cache
        if (!kIsWeb) {
          VideoCompress.deleteAllCache();
        }

        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green,
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline, color: Colors.white),
                const SizedBox(width: 8),
                Text(_isVideo ? AppStrings.videoUploadedSuccess : AppStrings.pinUploadedSuccess),
              ],
            ),
          ),
        );
      } else {
        final error = ref.read(pinsProvider).errorMessage;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text(error ?? AppStrings.uploadFailed),
          ),
        );
      }
    }
  }

  String _formatDuration(double seconds) {
    final int sec = seconds.round();
    final int minutes = sec ~/ 60;
    final int remainingSec = sec % 60;
    return '$minutes:${remainingSec.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final themeState = ref.watch(themeProvider);
    final isBusy = _isUploading || _isCompressing;
    final hasMedia = _imageBytes != null;
    final topInset = MediaQuery.paddingOf(context).top + AppDimensions.appBarHeight;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: Text(_isVideo ? AppStrings.createVideoPin : AppStrings.createPin),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: AppButton.primary(
              label: AppStrings.post,
              size: AppButtonSize.small,
              pill: true,
              isLoading: isBusy,
              onPressed: (hasMedia && !isBusy) ? _handleUpload : null,
            ),
          ),
        ],
      ),
      body: PatternBackground(
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: EdgeInsets.fromLTRB(16, topInset + 16, 16, 32),
          physics: const BouncingScrollPhysics(),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Compression or Upload Progress Indicator
                if (_isCompressing)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(AppStrings.compressingVideo,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '${(_compressionProgress * 100).toInt()}%',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: _compressionProgress > 0 ? _compressionProgress : null,
                          valueColor: AlwaysStoppedAnimation<Color>(themeState.primaryColor),
                        ),
                      ],
                    ),
                  )
                else if (_isUploading)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: LinearProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        themeState.primaryColor,
                      ),
                    ),
                  ),

                // Media Picker Container / Preview
                GestureDetector(
                  onTap: isBusy ? null : _showMediaSourceDialog,
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: 200,
                      maxHeight: 400,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.card(isDark),
                      borderRadius: AppDimensions.cardBorderRadius,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _isCompressing
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 40,
                                  height: 40,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: themeState.primaryColor,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(AppStrings.optimizingVideoSize,
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  AppStrings.compressionPercentCompleted((_compressionProgress * 100).toInt()),
                                  style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                                ),
                              ],
                            ),
                          )
                        : _imageBytes != null
                            ? Stack(
                                alignment: Alignment.center,
                                children: [
                                  Image.memory(
                                    _imageBytes!,
                                    fit: BoxFit.cover,
                                    width: double.infinity,
                                  ),
                                  // Video Badge Overlay
                                  if (_isVideo)
                                    Positioned(
                                      top: 12,
                                      left: 12,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(alpha: 0.7),
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.videocam_rounded,
                                              color: Colors.white,
                                              size: 16,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              _formatDuration(_videoDurationSeconds),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  // Edit / Change Button
                                  Positioned(
                                    top: 12,
                                    right: 12,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.6),
                                        shape: BoxShape.circle,
                                      ),
                                      child: IconButton(
                                        icon: const Icon(
                                          Icons.edit_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                        onPressed: _showMediaSourceDialog,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: themeState.primaryColor.withValues(
                                        alpha: 0.1,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.add_photo_alternate_rounded,
                                      size: 40,
                                      color: themeState.primaryColor,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 20),
                                    child: Text(
                                      AppStrings.chooseMedia,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    AppStrings.mediaFormatHint,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[500],
                                    ),
                                  ),
                                ],
                              ),
                  ),
                ),
                const SizedBox(height: 24),

                // Title Input
                TextFormField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: AppStrings.pinTitleLabel,
                    hintText: AppStrings.addCatchyTitle,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return AppStrings.enterTitlePrompt;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Description Input
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: AppStrings.descriptionOptional,
                    hintText: AppStrings.whatIsPinAboutNotes,
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),

                // Tags Section: Clean Two-Block Architecture
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(AppStrings.pinTagsLabel,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        TextButton.icon(
                          onPressed: _copyTagsFromLatestPin,
                          icon: const Icon(Icons.history_rounded, size: 16),
                          label: Text(AppStrings.copyFromLatestPin, style: TextStyle(fontSize: 12)),
                          style: TextButton.styleFrom(
                            foregroundColor: themeState.primaryColor,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Block A: Tag Chips (Wrap) + AI Loading Badge
                    if (_tags.isNotEmpty || _isTaggingLoading) ...[
                      Wrap(
                        spacing: AppDimensions.tagSpacing,
                        runSpacing: AppDimensions.tagRunSpacing,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ..._tags.map(
                            (tag) => AppTagChip(
                              label: tag,
                              onRemove: () => _removeTag(tag),
                            ),
                          ),
                          if (_isTaggingLoading)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: themeState.primaryColor.withValues(alpha: 0.12),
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
                                      valueColor: AlwaysStoppedAnimation<Color>(themeState.primaryColor),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    AppStrings.generatingTags,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: themeState.primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Block B: Permanent Tag Input Row
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _tagInputController,
                              focusNode: _tagFocusNode,
                              textInputAction: TextInputAction.done,
                              textCapitalization: TextCapitalization.none,
                              style: TextStyle(
                                fontSize: 14,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                              decoration: InputDecoration(
                                hintText: AppStrings.pinTagsHint,
                                hintStyle: TextStyle(
                                  fontSize: 13,
                                  color: isDark ? Colors.grey[500] : Colors.grey[400],
                                ),
                                isDense: true,
                                prefixIcon: Icon(
                                  Icons.tag_rounded,
                                  size: 18,
                                  color: themeState.primaryColor,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                              ),
                              onFieldSubmitted: (val) {
                                if (val.trim().isNotEmpty) {
                                  _addCustomTag(val);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            height: AppDimensions.buttonHeight,
                            child: AppButton.secondary(
                              label: AppStrings.add,
                              icon: Icons.add_rounded,
                              onPressed: () {
                                if (_tagInputController.text.trim().isNotEmpty) {
                                  _addCustomTag(_tagInputController.text);
                                } else {
                                  _tagFocusNode.requestFocus();
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                // Post Button (screen-space OKLAB gradient, zero glow)
                AppButton.primary(
                  label: _isUploading
                      ? AppStrings.uploadingMedia
                      : (_isVideo
                          ? AppStrings.uploadVideoPin
                          : AppStrings.uploadPinButton),
                  size: AppButtonSize.large,
                  pill: true,
                  isLoading: _isUploading,
                  expanded: true,
                  onPressed: (hasMedia && !isBusy) ? _handleUpload : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
