import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../core/pocketbase_client.dart';
import '../core/server_config.dart';

class ServerConfigState {
  final ServerConfig config;
  final ServerCapabilities capabilities;
  final bool isProbing;
  final String? errorMessage;

  const ServerConfigState({
    this.config = const ServerConfig(),
    this.capabilities = const ServerCapabilities.unknown(),
    this.isProbing = false,
    this.errorMessage,
  });

  ServerConfigState copyWith({
    ServerConfig? config,
    ServerCapabilities? capabilities,
    bool? isProbing,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ServerConfigState(
      config: config ?? this.config,
      capabilities: capabilities ?? this.capabilities,
      isProbing: isProbing ?? this.isProbing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ServerConfigNotifier extends StateNotifier<ServerConfigState> {
  ServerConfigNotifier()
      : super(
          ServerConfigState(
            config: PocketBaseService.isInitialized
                ? PocketBaseService.instance.config
                : const ServerConfig(),
            capabilities: AppConstants.capabilities,
          ),
        ) {
    if ((state.config.hasServerConfigured || state.config.hasLocalUrl) &&
        state.capabilities.checkedAt == null) {
      refreshDetails();
    }
  }

  /// Probes candidate URLs without modifying or persisting the active client.
  Future<ServerCapabilities> testConnection({
    required String primaryUrl,
    String localUrl = '',
  }) async {
    final candidate = ServerConfig(
      primaryUrl: ServerConfig.normalizeUrl(primaryUrl),
      localUrl: ServerConfig.normalizeUrl(localUrl),
    );
    return ApiConfig.probeServer(candidate);
  }

  /// Persists, probes, and rebinds [PocketBaseService] immediately.
  Future<ServerCapabilities> saveAndApply({
    required String primaryUrl,
    String localUrl = '',
  }) async {
    final normalized = ServerConfig(
      primaryUrl: ServerConfig.normalizeUrl(primaryUrl),
      localUrl: ServerConfig.normalizeUrl(localUrl),
    );
    state = state.copyWith(isProbing: true, clearError: true);
    try {
      final caps = await PocketBaseService.instance.reconfigure(normalized);
      state = state.copyWith(
        config: normalized,
        capabilities: caps,
        isProbing: false,
      );
      return caps;
    } catch (e) {
      state = state.copyWith(
        isProbing: false,
        errorMessage: e.toString(),
      );
      rethrow;
    }
  }

  /// Re-probes the currently configured server and refreshes live diagnostics.
  Future<void> refreshDetails() async {
    if (!state.config.hasServerConfigured && !state.config.hasLocalUrl) {
      return;
    }
    state = state.copyWith(isProbing: true, clearError: true);
    try {
      final caps = await ApiConfig.probeServer(state.config);
      if (!mounted) return;
      AppConstants.setServerCapabilities(caps);
      AppConstants.setActiveBaseUrl(caps.activeUrl);
      if (PocketBaseService.isInitialized && caps.activeUrl.isNotEmpty) {
        PocketBaseService.instance.pb.baseURL = caps.activeUrl;
      }
      state = state.copyWith(capabilities: caps, isProbing: false);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isProbing: false, errorMessage: e.toString());
    }
  }
}

final serverConfigProvider =
    StateNotifierProvider<ServerConfigNotifier, ServerConfigState>((ref) {
  return ServerConfigNotifier();
});
