import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pinberry/core/constants.dart';

typedef VideoProgressCallback = void Function(int received, int total);

class _DownloadTask {
  final String pinId;
  final String filename;
  final String url;
  final Completer<File?> completer;
  bool isPriority;
  CancelToken cancelToken;

  _DownloadTask({
    required this.pinId,
    required this.filename,
    required this.url,
    required this.completer,
    this.isPriority = false,
    CancelToken? cancelToken,
  }) : cancelToken = cancelToken ?? CancelToken();

  String get key => '$pinId:$filename';
}

/// Persistent on-disk video cache service with prioritized background queue.
/// Features:
/// 1. Instant (~50ms) offline playback when video is already on disk.
/// 2. Foreground pin prioritization: when a user opens a pin, it gets maximum bandwidth.
/// 3. Uninterrupted background caching: downloads continue even if the user leaves the pin.
/// 4. Shared progress broadcasting across widget rebuilds and revisits.
/// 5. Automatic LRU storage cleanup (500 MB max).
class VideoDiskCache {
  VideoDiskCache._();
  static final VideoDiskCache instance = VideoDiskCache._();

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: AppConstants.videoConnectTimeout,
      receiveTimeout: AppConstants.videoReceiveTimeout,
    ),
  );

  Directory? _cacheDir;

  /// Currently running download task
  _DownloadTask? _activeTask;

  /// Queue of pending background downloads
  final List<_DownloadTask> _queue = [];

  /// Active listeners for each download key
  final Map<String, Set<VideoProgressCallback>> _listeners = {};

  /// Current progress cache for fast lookup (received, total)
  final Map<String, (int, int)> _latestProgress = {};

  /// Maximum disk cache size in bytes
  static const int maxDiskCacheBytes = AppConstants.videoDiskCacheMaxBytes;

  Future<Directory> _getCacheDirectory() async {
    if (_cacheDir != null) return _cacheDir!;
    final baseDir = await getApplicationCacheDirectory();
    final dir = Directory('${baseDir.path}/pinberry_videos');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cacheDir = dir;
    return dir;
  }

  String _getFileName(String pinId, String filename) {
    final sanitizedPinId = pinId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    final sanitizedName = filename.replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '');
    return '${sanitizedPinId}_$sanitizedName';
  }

  /// Checks if a fully downloaded video exists in the local disk cache.
  Future<File?> getCachedFile(String pinId, String filename) async {
    if (pinId.isEmpty || filename.isEmpty || kIsWeb) return null;
    try {
      final dir = await _getCacheDirectory();
      final file = File('${dir.path}/${_getFileName(pinId, filename)}');
      if (await file.exists() && await file.length() > 0) {
        try {
          await file.setLastModified(DateTime.now());
        } catch (_) {}
        return file;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[VideoDiskCache] getCachedFile error: $e');
      }
    }
    return null;
  }

  /// Returns current progress ratio (0.0 to 1.0) if downloading, or null.
  double? getProgressRatio(String pinId, String filename) {
    final key = '$pinId:$filename';
    final progress = _latestProgress[key];
    if (progress != null && progress.$2 > 0) {
      return (progress.$1 / progress.$2).clamp(0.0, 1.0);
    }
    return null;
  }

  /// Adds a listener to an in-progress or queued download.
  void addProgressListener(String pinId, String filename, VideoProgressCallback callback) {
    final key = '$pinId:$filename';
    _listeners.putIfAbsent(key, () => <VideoProgressCallback>{}).add(callback);
    final progress = _latestProgress[key];
    if (progress != null) {
      callback(progress.$1, progress.$2);
    }
  }

  /// Removes a listener without interrupting the download.
  void removeProgressListener(String pinId, String filename, VideoProgressCallback callback) {
    final key = '$pinId:$filename';
    _listeners[key]?.remove(callback);
    if (_listeners[key]?.isEmpty == true) {
      _listeners.remove(key);
    }
  }

  /// Enqueues a video download.
  /// If [isForeground] is true, this task is prioritized over background tasks so the active pin
  /// downloads immediately without waiting.
  Future<File?> downloadAndCache({
    required String pinId,
    required String filename,
    required String url,
    bool isForeground = false,
    VideoProgressCallback? onProgress,
  }) async {
    if (url.isEmpty || filename.isEmpty || kIsWeb) return null;

    final existing = await getCachedFile(pinId, filename);
    if (existing != null) {
      final len = await existing.length();
      onProgress?.call(len, len);
      return existing;
    }

    final key = '$pinId:$filename';
    if (onProgress != null) {
      addProgressListener(pinId, filename, onProgress);
    }

    // 1. If this task is already active:
    if (_activeTask?.key == key) {
      if (isForeground) {
        _activeTask!.isPriority = true;
      }
      return _activeTask!.completer.future;
    }

    // 2. If this task is already queued:
    final queuedIndex = _queue.indexWhere((t) => t.key == key);
    if (queuedIndex != -1) {
      final task = _queue[queuedIndex];
      if (isForeground) {
        task.isPriority = true;
        _queue.removeAt(queuedIndex);
        _queue.insert(0, task);
        // If the active task is not priority, yield it so this foreground pin runs immediately
        if (_activeTask != null && !_activeTask!.isPriority) {
          _yieldActiveTask();
        }
      }
      return task.completer.future;
    }

    // 3. Create new task
    final completer = Completer<File?>();
    final task = _DownloadTask(
      pinId: pinId,
      filename: filename,
      url: url,
      completer: completer,
      isPriority: isForeground,
    );

    if (isForeground) {
      _queue.insert(0, task);
      if (_activeTask != null && !_activeTask!.isPriority) {
        _yieldActiveTask();
      } else if (_activeTask == null) {
        _processQueue();
      }
    } else {
      _queue.add(task);
      if (_activeTask == null) {
        _processQueue();
      }
    }

    return completer.future;
  }

  void _yieldActiveTask() {
    if (_activeTask == null) return;
    final task = _activeTask!;
    if (kDebugMode) {
      debugPrint('[VideoDiskCache] Yielding background task ${task.key} for priority task');
    }
    // Cancel current attempt without failing the completer
    task.cancelToken.cancel('Yielding for foreground priority');
    task.cancelToken = CancelToken();
    _activeTask = null;
    // Put back at the beginning of the queue (after any priority tasks)
    final insertIdx = _queue.indexWhere((t) => !t.isPriority);
    if (insertIdx == -1) {
      _queue.add(task);
    } else {
      _queue.insert(insertIdx, task);
    }
    _processQueue();
  }

  Future<void> _processQueue() async {
    if (_activeTask != null || _queue.isEmpty) return;

    final task = _queue.removeAt(0);
    _activeTask = task;

    try {
      final dir = await _getCacheDirectory();
      final targetFile = File('${dir.path}/${_getFileName(task.pinId, task.filename)}');
      final tempFile = File('${targetFile.path}.tmp');

      if (await tempFile.exists()) {
        await tempFile.delete();
      }

      await _dio.download(
        task.url,
        tempFile.path,
        cancelToken: task.cancelToken,
        deleteOnError: false,
        onReceiveProgress: (received, total) {
          _latestProgress[task.key] = (received, total);
          final listeners = _listeners[task.key];
          if (listeners != null) {
            for (final listener in List.of(listeners)) {
              try {
                listener(received, total);
              } catch (_) {}
            }
          }
        },
      );

      if (await tempFile.exists() && await tempFile.length() > 0) {
        if (await targetFile.exists()) {
          await targetFile.delete();
        }
        await tempFile.rename(targetFile.path);

        if (kDebugMode) {
          debugPrint('[VideoDiskCache] Cached video to ${targetFile.path}');
        }

        _pruneCacheIfNeeded();
        if (!task.completer.isCompleted) {
          task.completer.complete(targetFile);
        }
      } else {
        if (!task.completer.isCompleted) {
          task.completer.complete(null);
        }
      }
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) {
        if (kDebugMode) {
          debugPrint('[VideoDiskCache] Task ${task.key} was paused/yielded: ${e.message}');
        }
      } else {
        if (kDebugMode) {
          debugPrint('[VideoDiskCache] Download failed for ${task.key}: $e');
        }
        if (!task.completer.isCompleted) {
          task.completer.complete(null);
        }
      }
    } finally {
      if (_activeTask == task) {
        _activeTask = null;
      }
      _processQueue();
    }
  }

  /// Prunes oldest cached files if disk cache exceeds [maxDiskCacheBytes].
  Future<void> _pruneCacheIfNeeded() async {
    try {
      final dir = await _getCacheDirectory();
      final files = dir.listSync().whereType<File>().toList();

      int totalBytes = 0;
      final fileDetails = <MapEntry<File, DateTime>>[];

      for (final f in files) {
        try {
          final stat = await f.stat();
          totalBytes += stat.size;
          fileDetails.add(MapEntry(f, stat.modified));
        } catch (_) {}
      }

      if (totalBytes > maxDiskCacheBytes) {
        fileDetails.sort((a, b) => a.value.compareTo(b.value));

        for (final entry in fileDetails) {
          if (totalBytes <= maxDiskCacheBytes * AppConstants.cachePruneTargetRatio) break;
          try {
            final size = await entry.key.length();
            await entry.key.delete();
            totalBytes -= size;
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  /// Clears all cached videos
  Future<void> clearCache() async {
    try {
      final dir = await _getCacheDirectory();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
        _cacheDir = null;
      }
    } catch (_) {}
  }
}
