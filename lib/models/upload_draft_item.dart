import 'dart:typed_data';

import 'package:croppy/croppy.dart';

import '../core/constants.dart';

enum UploadItemStatus { preparing, idle, uploading, succeeded, failed }

/// Mutable draft state for a single photo or video inside the upload queue.
class UploadDraftItem {
  final String id;
  final bool isVideo;
  final String? originalPath;
  final Uint8List originalImageBytes;
  String? activePath;
  Uint8List imageBytes;
  String imageName;
  Uint8List? videoBytes;
  String? videoName;
  double? aspectRatio;
  String? dominantColor;
  double videoDurationSeconds;

  String title;
  String description;
  List<String> tags;

  bool isCropped;
  CroppableImageData? cropTransformations;
  bool isTagging;
  int tagGeneration;
  bool suggestRegenTags;
  bool isPrepared;
  bool isCancelled;
  double progress;

  UploadItemStatus status;
  String? errorMessage;

  UploadDraftItem({
    required this.id,
    required this.isVideo,
    this.originalPath,
    Uint8List? originalImageBytes,
    this.activePath,
    required this.imageBytes,
    required this.imageName,
    this.videoBytes,
    this.videoName,
    this.aspectRatio,
    this.dominantColor,
    this.videoDurationSeconds = 0.0,
    this.title = '',
    this.description = '',
    List<String>? tags,
    this.isCropped = false,
    this.cropTransformations,
    this.isTagging = false,
    this.tagGeneration = 0,
    this.suggestRegenTags = false,
    this.isPrepared = true,
    this.isCancelled = false,
    this.progress = 0.0,
    this.status = UploadItemStatus.idle,
    this.errorMessage,
  })  : originalImageBytes = originalImageBytes ?? imageBytes,
        tags = tags ?? [];

  /// Path to pass into the native image cropper (prefers original for non-destructive re-crops).
  String? get cropSourcePath => originalPath ?? activePath;
}

const Set<String> _kVideoExtensions = {
  '.mp4',
  '.mov',
  '.mkv',
  '.webm',
  '.avi',
  '.3gp',
  '.m4v',
};

/// Returns true if a video file is already small enough to upload directly
/// without client-side transcoding.
bool shouldSkipVideoCompression(int fileSizeBytes) {
  return fileSizeBytes <= AppConstants.videoSkipCompressMaxBytes;
}

/// Returns true if a picked media file is a video based on MIME type or extension.
bool isVideoFilename(String name, {String? mimeType}) {
  if (mimeType != null && mimeType.toLowerCase().startsWith('video/')) {
    return true;
  }
  final lower = name.trim().toLowerCase();
  final dot = lower.lastIndexOf('.');
  if (dot == -1) return false;
  return _kVideoExtensions.contains(lower.substring(dot));
}

/// Returns the first index whose trimmed title is empty, or `-1` if all items are titled.
int findFirstMissingTitleIndex(List<UploadDraftItem> items) {
  for (var i = 0; i < items.length; i++) {
    if (items[i].title.trim().isEmpty) {
      return i;
    }
  }
  return -1;
}

/// Aggregates deduplicated tags across an uploaded batch ordered by frequency
/// (most-shared tags first, preserving encounter order on ties), capped at [maxTags].
List<String> aggregateBatchRecentTags(
  List<List<String>> uploadedTagLists, {
  int maxTags = 12,
}) {
  final counts = <String, int>{};
  final order = <String>[];

  for (final tagList in uploadedTagLists) {
    final seenInPin = <String>{};
    for (final raw in tagList) {
      final tag = raw.trim().toLowerCase();
      if (tag.isEmpty || !seenInPin.add(tag)) continue;
      if (!counts.containsKey(tag)) {
        order.add(tag);
        counts[tag] = 1;
      } else {
        counts[tag] = counts[tag]! + 1;
      }
    }
  }

  order.sort((a, b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));
  return order.length > maxTags ? order.sublist(0, maxTags) : order;
}
