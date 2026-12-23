/// Normalized server configuration for Pinberry.
/// Public builds ship with empty defaults; users configure their own
/// PocketBase (or PocketBase + Cloudflare Worker) URL in-app via Advanced.
class ServerConfig {
  final String primaryUrl;
  final String localUrl;

  const ServerConfig({
    this.primaryUrl = '',
    this.localUrl = '',
  });

  bool get hasServerConfigured => primaryUrl.isNotEmpty;
  bool get hasLocalUrl => localUrl.isNotEmpty;

  /// Trims whitespace and removes trailing slashes.
  static String normalizeUrl(String raw) {
    var trimmed = raw.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Validates that [raw] is a syntactically valid `http://` or `https://` URL with a host.
  static bool isValidUrl(String raw) {
    final normalized = normalizeUrl(raw);
    if (normalized.isEmpty) return false;
    final uri = Uri.tryParse(normalized);
    if (uri == null) return false;
    final scheme = uri.scheme.toLowerCase();
    return (scheme == 'http' || scheme == 'https') && uri.host.isNotEmpty;
  }

  ServerConfig copyWith({
    String? primaryUrl,
    String? localUrl,
  }) {
    return ServerConfig(
      primaryUrl: primaryUrl != null ? normalizeUrl(primaryUrl) : this.primaryUrl,
      localUrl: localUrl != null ? normalizeUrl(localUrl) : this.localUrl,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServerConfig &&
          runtimeType == other.runtimeType &&
          primaryUrl == other.primaryUrl &&
          localUrl == other.localUrl;

  @override
  int get hashCode => primaryUrl.hashCode ^ localUrl.hashCode;
}

/// Auto-detected server capabilities and live diagnostics.
class ServerCapabilities {
  final bool isCloudflareWorker;
  final bool supportsShareLinks;
  final bool supportsEdgeVideo;
  final bool supportsAiTagging;
  final String backendProvider;
  final String connectionType;
  final String activeUrl;
  final String? resolvedIp;
  final int? latencyMs;
  final bool isReachable;
  final DateTime? checkedAt;

  const ServerCapabilities({
    this.isCloudflareWorker = false,
    this.supportsShareLinks = false,
    this.supportsEdgeVideo = false,
    this.supportsAiTagging = false,
    this.backendProvider = 'PocketBase',
    this.connectionType = 'Remote HTTPS',
    this.activeUrl = '',
    this.resolvedIp,
    this.latencyMs,
    this.isReachable = false,
    this.checkedAt,
  });

  const ServerCapabilities.unknown({
    this.activeUrl = '',
  })  : isCloudflareWorker = false,
        supportsShareLinks = false,
        supportsEdgeVideo = false,
        supportsAiTagging = false,
        backendProvider = 'PocketBase',
        connectionType = 'Not connected',
        resolvedIp = null,
        latencyMs = null,
        isReachable = false,
        checkedAt = null;
}
