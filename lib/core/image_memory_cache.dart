import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:pinberry/core/constants.dart';

import 'pocketbase_client.dart';

class _DiskPruneArgs {
  final String dirPath;
  final int maxDiskBytes;
  final double pruneTargetRatio;

  const _DiskPruneArgs({
    required this.dirPath,
    required this.maxDiskBytes,
    required this.pruneTargetRatio,
  });
}

/// Runs completely on a background OS thread via [Isolate.run] so directory
/// enumeration, `stat()`, LRU sorting, and deletions never stall UI frames.
Future<void> _pruneDiskIsolate(_DiskPruneArgs args) async {
  final dir = Directory(args.dirPath);
  if (!await dir.exists()) return;

  var total = 0;
  final fileStats = <(File, DateTime, int)>[];
  await for (final entity in dir.list(followLinks: false)) {
    if (entity is! File) continue;
    try {
      final stat = await entity.stat();
      total += stat.size;
      fileStats.add((entity, stat.modified, stat.size));
    } catch (_) {}
  }

  if (total <= args.maxDiskBytes) return;

  final targetBytes = args.maxDiskBytes * args.pruneTargetRatio;
  fileStats.sort((a, b) => a.$2.compareTo(b.$2));
  for (final entry in fileStats) {
    if (total <= targetBytes) break;
    try {
      await entry.$1.delete();
      total -= entry.$3;
    } catch (_) {}
  }
}

/// Two-tier image cache for pin thumbnails and full-resolution photos.
/// Tier 1 (L1): In-memory RAM cache (+ cached [MemoryImage] providers for 0ms
/// GPU texture reuse across PinCard, Hero shuttle, and PinDetailScreen).
/// Tier 2 (L2): Persistent on-disk storage pruned asynchronously on a background
/// isolate via [Isolate.run].
class ImageMemoryCache {
  ImageMemoryCache._();
  static final ImageMemoryCache instance = ImageMemoryCache._();

  final Map<String, Uint8List> _cache = <String, Uint8List>{};
  final Map<String, MemoryImage> _providerCache = <String, MemoryImage>{};
  final Map<String, Future<Uint8List?>> _inFlight = <String, Future<Uint8List?>>{};
  final Map<String, double> _aspectRatioCache = <String, double>{};

  static const int maxEntries = AppConstants.imageMemoryCacheMaxEntries;
  static const int maxDiskBytes = AppConstants.imageDiskCacheMaxBytes;
  static const int _pruneWriteThreshold = 20;
  static const Duration _pruneInterval = Duration(seconds: 60);

  Directory? _cacheDir;
  int _writesSinceLastPrune = 0;
  DateTime _lastPruneTime = DateTime.fromMillisecondsSinceEpoch(0);
  bool _isPruning = false;

  Future<Directory> _getDiskDir() async {
    if (_cacheDir != null) return _cacheDir!;
    final baseDir = await getApplicationCacheDirectory();
    final dir = Directory('${baseDir.path}/pinberry_images');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cacheDir = dir;
    return dir;
  }

  String _getDiskKey(String url) {
    try {
      final uri = Uri.parse(url);
      final segments = uri.pathSegments;
      final name = segments.isNotEmpty ? segments.last : 'img';
      final pinId = segments.length > 1 ? segments[segments.length - 2] : '';
      final query = uri.hasQuery
          ? '_${uri.query.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')}'
          : '';
      final safeName = name.replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '');
      final safePinId = pinId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
      if (safePinId.isNotEmpty) {
        return '${safePinId}_$safeName$query';
      }
    } catch (_) {}
    return 'img_${url.hashCode.abs()}';
  }

  Future<File> _getDiskFile(String url) async {
    final dir = await _getDiskDir();
    return File('${dir.path}/${_getDiskKey(url)}');
  }

  bool contains(String key) => _cache.containsKey(key);

  Uint8List? get(String key) => _cache[key];

  /// Returns a cached [MemoryImage] instance for [key] so Flutter's GPU
  /// `imageCache` reuses the exact decoded texture across widgets and Heroes.
  MemoryImage? getImageProvider(String key) {
    final existing = _providerCache[key];
    if (existing != null) return existing;
    final bytes = _cache[key];
    if (bytes == null) return null;
    final provider = MemoryImage(bytes);
    _providerCache[key] = provider;
    return provider;
  }

  void put(String key, Uint8List bytes) {
    if (key.isEmpty || bytes.isEmpty) return;
    if (_cache.length >= maxEntries && !_cache.containsKey(key)) {
      final oldestKey = _cache.keys.first;
      _cache.remove(oldestKey);
      _providerCache.remove(oldestKey);
    }
    _cache[key] = bytes;
    _providerCache[key] = MemoryImage(bytes);
  }

  double? getAspectRatio(String key) => _aspectRatioCache[key];

  void putAspectRatio(String key, double ratio) {
    if (key.isEmpty || ratio <= 0) return;
    _aspectRatioCache[key] = ratio;
  }

  Future<void> _saveToDisk(String url, Uint8List bytes) async {
    if (kIsWeb) return;
    try {
      final file = await _getDiskFile(url);
      if (!await file.parent.exists()) {
        await file.parent.create(recursive: true);
      }
      final temp = File('${file.path}.tmp');
      await temp.writeAsBytes(bytes, flush: true);
      if (await file.exists()) {
        await file.delete();
      }
      await temp.rename(file.path);
      _writesSinceLastPrune++;
      _pruneDiskIfNeeded();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[ImageMemoryCache] Failed saving to disk: $e');
      }
    }
  }

  Future<void> _pruneDiskIfNeeded() async {
    if (kIsWeb || _isPruning) return;
    final now = DateTime.now();
    if (_writesSinceLastPrune < _pruneWriteThreshold &&
        now.difference(_lastPruneTime) < _pruneInterval) {
      return;
    }

    _isPruning = true;
    _writesSinceLastPrune = 0;
    _lastPruneTime = now;
    try {
      final dir = await _getDiskDir();
      final args = _DiskPruneArgs(
        dirPath: dir.path,
        maxDiskBytes: maxDiskBytes,
        pruneTargetRatio: AppConstants.cachePruneTargetRatio,
      );
      await Isolate.run(() => _pruneDiskIsolate(args));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[ImageMemoryCache] Background disk prune failed: $e');
      }
    } finally {
      _isPruning = false;
    }
  }

  void remove(String key) {
    _cache.remove(key);
    _providerCache.remove(key);
  }

  void clear() {
    _cache.clear();
    _providerCache.clear();
  }

  /// Fetches an image with auth token and caches the result in both L1 RAM and L2 Disk.
  /// Concurrent requests for the same [url] share one in-flight future.
  Future<Uint8List?> fetchAndCache({
    required String url,
    String? fallbackUrl,
  }) async {
    if (url.isEmpty) return null;

    // 1. Check Tier 1: L1 RAM cache (0ms instant access)
    final cached = get(url);
    if (cached != null) {
      return cached;
    }

    // 2. Deduplicate concurrent in-flight reads/downloads for the same URL
    final existing = _inFlight[url];
    if (existing != null) {
      return existing;
    }

    final future = _fetchAndCacheInternal(url: url, fallbackUrl: fallbackUrl);
    _inFlight[url] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(url);
    }
  }

  Future<Uint8List?> _fetchAndCacheInternal({
    required String url,
    String? fallbackUrl,
  }) async {
    // 2. Check Tier 2: L2 Persistent Disk cache (~2ms flash storage access)
    if (!kIsWeb) {
      try {
        final diskFile = await _getDiskFile(url);
        if (await diskFile.exists() && await diskFile.length() > 0) {
          final bytes = await diskFile.readAsBytes();
          if (bytes.isNotEmpty) {
            put(url, bytes);
            return bytes;
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[ImageMemoryCache] Disk read error: $e');
        }
      }
    }

    // 3. Tier 3: Fetch from network via HTTP GET
    final token = PocketBaseService.instance.pb.authStore.token;
    final headers = <String, String>{};
    if (token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    try {
      // DEBUG ONLY: Inject simulated network latency if enabled
      await AppConstants.simulateDebugLatency();

      final response = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(AppConstants.imageHttpTimeout);

      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        put(url, response.bodyBytes);
        _saveToDisk(url, response.bodyBytes);
        return response.bodyBytes;
      }

      // Fallback URL (e.g. original image if thumbnail endpoint returned 404)
      if (fallbackUrl != null && fallbackUrl.isNotEmpty && fallbackUrl != url) {
        return await fetchAndCache(url: fallbackUrl);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[ImageMemoryCache] Failed loading $url: $e');
      }
      if (fallbackUrl != null && fallbackUrl.isNotEmpty && fallbackUrl != url) {
        return await fetchAndCache(url: fallbackUrl);
      }
    }
    return null;
  }
}
