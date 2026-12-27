import 'package:flutter/foundation.dart';

import 'server_config.dart';

/// Centralized configuration for network endpoints, timeouts, cache limits,
/// and layout parameters. Public builds contain zero personal server addresses;
/// optional private defaults can be supplied at compile time via
/// `--dart-define-from-file=.env.local.json`.
class AppConstants {
  AppConstants._();

  // =========================================================================
  // 1. Backend & Network Endpoints (Dynamic — Zero Hardcoded Private Servers)
  // =========================================================================
  static const String defaultServerUrl =
      String.fromEnvironment('DEFAULT_SERVER_URL');
  static const String defaultLocalUrl =
      String.fromEnvironment('DEFAULT_LOCAL_URL');

  /// Active PocketBase endpoint resolved at startup or after server reconfiguration.
  static String _activeBaseUrl = '';

  /// Primary remote HTTPS server URL (used for sharing & Worker gateway features).
  static String _primaryServerUrl = '';

  /// Auto-detected server capabilities (Worker vs direct PocketBase).
  static ServerCapabilities _capabilities = const ServerCapabilities.unknown();

  static String get pbBaseUrl => _activeBaseUrl;
  static String get primaryServerUrl =>
      _primaryServerUrl.isNotEmpty ? _primaryServerUrl : _activeBaseUrl;
  static ServerCapabilities get capabilities => _capabilities;

  static void setActiveBaseUrl(String url) {
    _activeBaseUrl = ServerConfig.normalizeUrl(url);
  }

  static void setPrimaryServerUrl(String url) {
    _primaryServerUrl = ServerConfig.normalizeUrl(url);
  }

  static void setServerCapabilities(ServerCapabilities caps) {
    _capabilities = caps;
  }

  // PocketBase Collections
  static const String usersCollection = 'users';
  static const String pinsCollection = 'pins';
  static const String likesCollection = 'likes';
  static const String commentsCollection = 'comments';
  static const String albumsCollection = 'albums';

  // Secure Storage Keys
  static const String storageKeyAuthToken = 'pb_auth_token';
  static const String storageKeyAuthModel = 'pb_auth_model';
  static const String storageKeyAutoTaggingEnabled = 'pb_auto_tagging_enabled';
  static const String storageKeyLatestUploadedTags = 'pb_latest_uploaded_tags';
  static const String storageKeyShowLikeCounts = 'pb_show_like_counts';
  static const String storageKeyLanguageCode = 'pb_language_code';
  static const String storageKeyFilterConfig = 'pb_filter_config';
  static const String storageKeyServerPrimaryUrl = 'pb_server_primary_url';
  static const String storageKeyServerLocalUrl = 'pb_server_local_url';

  // App Metadata
  static const String appName = 'Pinberry';

  // =========================================================================
  // 2. Network Timeouts
  // =========================================================================
  /// Fast TCP socket probe timeout when checking an optional user-configured LAN URL
  static const Duration localProbeTimeout = Duration(milliseconds: 400);

  /// HTTP timeout for downloading image thumbnails and full-res photos
  static const Duration imageHttpTimeout = Duration(seconds: 25);

  /// Video connection timeout when opening an HTTP stream via Dio
  static const Duration videoConnectTimeout = Duration(seconds: 30);

  /// Video receive/download timeout for reading data chunks via Dio
  static const Duration videoReceiveTimeout = Duration(seconds: 60);

  /// Player initialization timeout when loading a video from local on-disk cache
  static const Duration videoLocalInitTimeout = Duration(seconds: 5);

  /// Player initialization timeout when streaming a video over cellular/network
  static const Duration videoNetworkInitTimeout = Duration(seconds: 35);

  /// Cloudflare Workers AI vision auto-tagging request timeout
  static const Duration aiTaggingTimeout = Duration(seconds: 12);

  /// Image fetch timeout when preparing an asset to share via system share sheet
  static const Duration shareImageDownloadTimeout = Duration(seconds: 8);

  // =========================================================================
  // 3. Cache & Storage Limits
  // =========================================================================
  /// Maximum number of decoded images kept in Tier 1 (L1) RAM cache
  static const int imageMemoryCacheMaxEntries = 400;

  /// Maximum disk space allocated for Tier 2 (L2) image thumbnail disk cache (200 MB default)
  static const int imageDiskCacheMaxBytes = 200 * 1024 * 1024;

  /// Maximum disk space allocated for persistent video disk cache (500 MB default)
  static const int videoDiskCacheMaxBytes = 500 * 1024 * 1024;

  /// Cache prune target ratio (e.g. prune down to 80% of max limit when exceeded)
  static const double cachePruneTargetRatio = 0.8;

  /// Maximum pins permitted in a single album (PocketBase schema limit)
  static const int maxAlbumPinsCount = 50;

  /// Maximum video upload size in bytes (30 MB PocketBase limit)
  static const int maxVideoFileSize = 31457280;

  /// Videos at or below this size skip client-side transcoding completely
  /// (prevents stalling on high-res AV1 / multi-track OBS recordings).
  static const int videoSkipCompressMaxBytes = 15 * 1024 * 1024;

  /// Cancel client-side video compression if progress stalls for this long
  static const Duration videoCompressStallTimeout = Duration(seconds: 20);

  /// Hard ceiling on a single client-side video compression attempt
  static const Duration videoCompressMaxDuration = Duration(seconds: 45);

  /// Maximum photo upload size in bytes (21 MB PocketBase limit)
  static const int maxPhotoFileSize = 22020096;

  /// Maximum items allowed in a single batch upload
  static const int maxBatchUploadCount = 10;

  /// Maximum parallel AI auto-tagging requests during batch selection
  static const int maxConcurrentAutoTagRequests = 2;

  // =========================================================================
  // 4. Feed & Media Layout Parameters
  // =========================================================================
  /// Number of pins fetched per page during feed pagination
  static const int pinsPerPage = 12;

  /// PocketBase image thumbnail query
  static const String thumbnailQuery = '?thumb=400x0';

  /// Minimum aspect ratio allowed for pin card layout (tall portrait e.g. 9:16 = 0.562)
  static const double pinMinAspectRatio = 0.55;

  /// Maximum aspect ratio allowed for pin card layout (landscape e.g. 16:9 = 1.777)
  static const double pinMaxAspectRatio = 1.80;

  /// Minimum buffering progress change to trigger a UI rebuild in video player
  static const double videoBufferProgressThreshold = 0.05;

  /// Maximum image dimension when downscaling for Cloudflare Workers AI vision
  static const int aiTaggingMaxDimension = 512;

  // =========================================================================
  // 5. DEBUG ONLY: Fake Latency Testing
  // =========================================================================
  /// Set `debugEnableFakeLatency = true` to simulate slow network conditions in debug mode
  static const bool debugEnableFakeLatency = false;
  static const int debugFakeLatencyMs = 1200;

  /// Injects simulated network latency during debug mode testing
  static Future<void> simulateDebugLatency([int? ms]) async {
    if (kDebugMode && debugEnableFakeLatency) {
      await Future.delayed(Duration(milliseconds: ms ?? debugFakeLatencyMs));
    }
  }
}
