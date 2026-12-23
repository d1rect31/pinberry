import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:pocketbase/pocketbase.dart';

import 'constants.dart';
import 'server_config.dart';

class ApiConfig {
  ApiConfig._();

  /// Quick reachability check for an optional user-configured Local LAN URL.
  /// Never runs when [localUrl] is empty.
  static Future<bool> isLocalReachable(
    String localUrl, {
    Duration timeout = AppConstants.localProbeTimeout,
  }) async {
    final normalized = ServerConfig.normalizeUrl(localUrl);
    if (!ServerConfig.isValidUrl(normalized)) return false;

    final uri = Uri.parse(normalized);
    final port = uri.hasPort
        ? uri.port
        : (uri.scheme.toLowerCase() == 'https' ? 443 : 80);

    try {
      if (kIsWeb) {
        final response = await http
            .get(Uri.parse('$normalized/api/health'))
            .timeout(timeout);
        return response.statusCode == 200;
      } else {
        final socket = await io.Socket.connect(
          uri.host,
          port,
          timeout: timeout,
        );
        socket.destroy();
        return true;
      }
    } catch (_) {
      return false;
    }
  }

  /// Resolves the active base URL for [config].
  /// Only probes [config.localUrl] if the user explicitly configured one.
  static Future<({String activeUrl, bool isLocal})> resolveActiveEndpoint(
    ServerConfig config,
  ) async {
    if (config.hasLocalUrl) {
      final localOk = await isLocalReachable(config.localUrl);
      if (localOk) {
        if (kDebugMode) {
          debugPrint('[ApiConfig] Configured Local LAN reachable: ${config.localUrl}');
        }
        return (activeUrl: config.localUrl, isLocal: true);
      }
    }

    return (activeUrl: config.primaryUrl, isLocal: false);
  }

  static Future<String> resolveActiveBaseUrl(ServerConfig config) async {
    final resolved = await resolveActiveEndpoint(config);
    return resolved.activeUrl;
  }

  /// Probes the server for health, latency, resolved IP address, and optional
  /// Pinberry Cloudflare Worker capabilities (`/api/pinberry/info`).
  static Future<ServerCapabilities> probeServer(ServerConfig config) async {
    if (!config.hasServerConfigured && !config.hasLocalUrl) {
      return const ServerCapabilities.unknown();
    }

    final resolved = await resolveActiveEndpoint(config);
    final activeUrl = resolved.activeUrl;
    final isLocal = resolved.isLocal;

    if (activeUrl.isEmpty || !ServerConfig.isValidUrl(activeUrl)) {
      return const ServerCapabilities.unknown();
    }

    var isReachable = false;
    int? latencyMs;
    var isWorker = false;
    var supportsShareLinks = false;
    var supportsEdgeVideo = false;
    var supportsAiTagging = false;

    // 1. Health & latency check on active URL
    final sw = Stopwatch()..start();
    try {
      final healthRes = await http
          .get(Uri.parse('$activeUrl/api/health'))
          .timeout(const Duration(seconds: 5));
      sw.stop();
      if (healthRes.statusCode == 200) {
        isReachable = true;
        latencyMs = sw.elapsedMilliseconds;
      }
      if (healthRes.headers['x-pinberry-worker'] == '1') {
        isWorker = true;
      }
    } catch (_) {
      sw.stop();
    }

    // 2. Probe primary URL for Pinberry Cloudflare Worker capabilities
    final infoBase = config.hasServerConfigured ? config.primaryUrl : activeUrl;
    if (ServerConfig.isValidUrl(infoBase)) {
      try {
        final infoRes = await http
            .get(Uri.parse('$infoBase/api/pinberry/info'))
            .timeout(const Duration(seconds: 4));
        if (infoRes.headers['x-pinberry-worker'] == '1') {
          isWorker = true;
        }
        if (infoRes.statusCode == 200) {
          final decoded = jsonDecode(infoRes.body);
          if (decoded is Map<String, dynamic> &&
              decoded['service'] == 'pinberry-worker') {
            isWorker = true;
            isReachable = true;
            final features = decoded['features'];
            if (features is Map<String, dynamic>) {
              supportsShareLinks = features['shareLinks'] == true;
              supportsEdgeVideo = features['edgeVideo'] == true;
              supportsAiTagging = features['aiTagging'] == true;
            } else {
              supportsShareLinks = true;
              supportsEdgeVideo = true;
              supportsAiTagging = true;
            }
          }
        }
      } catch (_) {
        // Direct PocketBase servers return 404 or non-JSON; treat as plain PocketBase.
      }
    }

    if (isWorker && !supportsShareLinks && !supportsEdgeVideo && !supportsAiTagging) {
      supportsShareLinks = true;
      supportsEdgeVideo = true;
      supportsAiTagging = true;
    }

    // 3. Resolve IP address on non-web platforms (only if reachable or literal IP)
    String? resolvedIp;
    if (!kIsWeb) {
      try {
        final host = Uri.parse(activeUrl).host;
        if (io.InternetAddress.tryParse(host) != null) {
          resolvedIp = host;
        } else if (isReachable && host.isNotEmpty) {
          final addresses = await io.InternetAddress.lookup(host)
              .timeout(const Duration(seconds: 2));
          if (addresses.isNotEmpty) {
            final ipv4 = addresses.where(
              (a) => a.type == io.InternetAddressType.IPv4,
            );
            resolvedIp = (ipv4.isNotEmpty ? ipv4.first : addresses.first).address;
          }
        }
      } catch (_) {}
    }

    final scheme = Uri.tryParse(activeUrl)?.scheme.toLowerCase();
    final connectionType = isLocal
        ? 'Local LAN'
        : (scheme == 'https' ? 'Remote HTTPS' : 'Remote HTTP');

    return ServerCapabilities(
      isCloudflareWorker: isWorker,
      supportsShareLinks: supportsShareLinks,
      supportsEdgeVideo: supportsEdgeVideo,
      supportsAiTagging: supportsAiTagging,
      backendProvider:
          isWorker ? 'PocketBase + Cloudflare Worker' : 'PocketBase',
      connectionType: connectionType,
      activeUrl: activeUrl,
      resolvedIp: resolvedIp,
      latencyMs: latencyMs,
      isReachable: isReachable,
      checkedAt: DateTime.now(),
    );
  }
}

class PocketBaseService {
  static PocketBaseService? _instance;
  late final PocketBase pb;
  final FlutterSecureStorage _storage;
  ServerConfig _config;

  PocketBaseService._(this.pb, this._storage, this._config);

  static bool get isInitialized => _instance != null;

  static PocketBaseService get instance {
    if (_instance == null) {
      throw StateError(
        'PocketBaseService has not been initialized. Call initialize() first.',
      );
    }
    return _instance!;
  }

  ServerConfig get config => _config;

  static Future<PocketBaseService> initialize() async {
    if (_instance != null) {
      return _instance!;
    }

    const storage = FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
    );

    final initialAuth = await storage.read(key: AppConstants.storageKeyAuthToken);
    final savedPrimary =
        await storage.read(key: AppConstants.storageKeyServerPrimaryUrl);
    final savedLocal =
        await storage.read(key: AppConstants.storageKeyServerLocalUrl);

    final primary = ServerConfig.normalizeUrl(
      (savedPrimary != null && savedPrimary.isNotEmpty)
          ? savedPrimary
          : AppConstants.defaultServerUrl,
    );
    final local = ServerConfig.normalizeUrl(
      (savedLocal != null && savedLocal.isNotEmpty)
          ? savedLocal
          : AppConstants.defaultLocalUrl,
    );

    final config = ServerConfig(primaryUrl: primary, localUrl: local);

    final authStore = AsyncAuthStore(
      save: (String data) async {
        await storage.write(key: AppConstants.storageKeyAuthToken, value: data);
      },
      clear: () async {
        await storage.delete(key: AppConstants.storageKeyAuthToken);
      },
      initial: initialAuth,
    );

    final activeBaseUrl = config.hasServerConfigured || config.hasLocalUrl
        ? await ApiConfig.resolveActiveBaseUrl(config)
        : '';

    AppConstants.setPrimaryServerUrl(config.primaryUrl);
    AppConstants.setActiveBaseUrl(activeBaseUrl);

    final pbClient = PocketBase(activeBaseUrl, authStore: authStore);
    _instance = PocketBaseService._(pbClient, storage, config);

    if (config.hasServerConfigured || config.hasLocalUrl) {
      unawaited(
        ApiConfig.probeServer(config).then((caps) {
          AppConstants.setServerCapabilities(caps);
        }),
      );
    }

    return _instance!;
  }

  /// Persists [newConfig], probes capabilities, and rebinds the active client
  /// without restarting the app.
  Future<ServerCapabilities> reconfigure(ServerConfig newConfig) async {
    final normalized = ServerConfig(
      primaryUrl: ServerConfig.normalizeUrl(newConfig.primaryUrl),
      localUrl: ServerConfig.normalizeUrl(newConfig.localUrl),
    );

    if (normalized.primaryUrl.isNotEmpty) {
      await _storage.write(
        key: AppConstants.storageKeyServerPrimaryUrl,
        value: normalized.primaryUrl,
      );
    } else {
      await _storage.delete(key: AppConstants.storageKeyServerPrimaryUrl);
    }

    if (normalized.localUrl.isNotEmpty) {
      await _storage.write(
        key: AppConstants.storageKeyServerLocalUrl,
        value: normalized.localUrl,
      );
    } else {
      await _storage.delete(key: AppConstants.storageKeyServerLocalUrl);
    }

    _config = normalized;
    final caps = await ApiConfig.probeServer(normalized);

    pb.baseURL = caps.activeUrl;
    AppConstants.setPrimaryServerUrl(normalized.primaryUrl);
    AppConstants.setActiveBaseUrl(caps.activeUrl);
    AppConstants.setServerCapabilities(caps);
    return caps;
  }

  @visibleForTesting
  static void initializeForTesting(
    PocketBase client, [
    FlutterSecureStorage? storage,
    ServerConfig? config,
  ]) {
    final effectiveConfig = config ??
        ServerConfig(primaryUrl: ServerConfig.normalizeUrl(client.baseURL));
    AppConstants.setPrimaryServerUrl(effectiveConfig.primaryUrl);
    AppConstants.setActiveBaseUrl(client.baseURL);
    _instance = PocketBaseService._(
      client,
      storage ?? const FlutterSecureStorage(),
      effectiveConfig,
    );
  }

  /// Executes a PocketBase action with a configurable timeout on the active base URL.
  Future<T> execute<T>(
    Future<T> Function(PocketBase client) action, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    if (pb.baseURL.isEmpty) {
      throw StateError('No server URL configured.');
    }
    return await action(pb).timeout(timeout);
  }

  /// Backward-compatible alias for execute
  Future<T> executeWithAutoFailover<T>(
    Future<T> Function(PocketBase client) action, {
    Duration timeout = const Duration(seconds: 15),
  }) =>
      execute(action, timeout: timeout);

  FlutterSecureStorage get storage => _storage;

  RecordModel? get currentUser {
    if (pb.authStore.isValid && pb.authStore.record != null) {
      return pb.authStore.record;
    }
    return null;
  }

  bool get isAuthenticated => pb.authStore.isValid;
}

final pocketBaseServiceProvider = Provider<PocketBaseService>((ref) {
  return PocketBaseService.instance;
});

final pocketBaseClientProvider = Provider<PocketBase>((ref) {
  return ref.watch(pocketBaseServiceProvider).pb;
});
