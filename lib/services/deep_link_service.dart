import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/albums_provider.dart';
import '../providers/pins_provider.dart';
import '../screens/album_detail_screen.dart';
import 'pin_navigation_controller.dart';

enum DeepLinkType { pin, album }

class DeepLinkDestination {
  final DeepLinkType type;
  final String id;

  const DeepLinkDestination({required this.type, required this.id});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeepLinkDestination &&
          runtimeType == other.runtimeType &&
          type == other.type &&
          id == other.id;

  @override
  int get hashCode => type.hashCode ^ id.hashCode;

  @override
  String toString() => 'DeepLinkDestination($type, $id)';
}

class DeepLinkService {
  DeepLinkService._();
  static final DeepLinkService instance = DeepLinkService._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSubscription;
  WidgetRef? _ref;

  DeepLinkDestination? _pendingDestination;
  bool _isNavigating = false;

  static final RegExp _validIdPattern = RegExp(r'^[a-zA-Z0-9_-]{1,32}$');

  /// Pure parser helper converting an incoming deep link URI into a destination.
  static DeepLinkDestination? parseUri(Uri uri) {
    // Reject traversal attempts before/after URI normalization
    if (uri.toString().contains('..') || uri.path.contains('..')) {
      return null;
    }

    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();

    bool isValidId(String id) => _validIdPattern.hasMatch(id);

    // 1. Custom scheme: pinberry://pin/<id>, pinberry://p/<id>, pinberry://album/<id>
    if (scheme == 'pinberry') {
      if (host == 'pin' || host == 'p') {
        if (segments.length != 1) return null;
        final id = segments.first;
        if (isValidId(id)) {
          return DeepLinkDestination(type: DeepLinkType.pin, id: id);
        }
      }
      if (host == 'album' || host == 'a') {
        if (segments.length != 1) return null;
        final id = segments.first;
        if (isValidId(id)) {
          return DeepLinkDestination(type: DeepLinkType.album, id: id);
        }
      }
      if (segments.length == 2) {
        final prefix = segments[0].toLowerCase();
        final id = segments[1];
        if (!isValidId(id)) return null;
        if (prefix == 'pin' || prefix == 'p') {
          return DeepLinkDestination(type: DeepLinkType.pin, id: id);
        }
        if (prefix == 'album' || prefix == 'a') {
          return DeepLinkDestination(type: DeepLinkType.album, id: id);
        }
      }
    }

    // 2. Web URLs: https://<server>/p/<id> or /a/<id>
    if (scheme == 'http' || scheme == 'https') {
      if (segments.length == 2) {
        final prefix = segments[0].toLowerCase();
        final id = segments[1];
        if (!isValidId(id)) return null;
        if (prefix == 'p' || prefix == 'pin') {
          return DeepLinkDestination(type: DeepLinkType.pin, id: id);
        }
        if (prefix == 'a' || prefix == 'album') {
          return DeepLinkDestination(type: DeepLinkType.album, id: id);
        }
      }
    }

    return null;
  }

  /// Initializes deep link listening on app startup.
  Future<void> initialize(WidgetRef ref) async {
    _ref = ref;

    // 1. Handle initial launch link (cold start)
    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        final destination = parseUri(initialUri);
        if (destination != null) {
          _pendingDestination = destination;
          if (kDebugMode) {
            debugPrint('[DeepLinkService] Captured initial link: $initialUri -> $destination');
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[DeepLinkService] Error getting initial link: $e');
      }
    }

    // 2. Listen to continuous incoming link stream (while running in foreground/background)
    _linkSubscription?.cancel();
    _linkSubscription = _appLinks.uriLinkStream.listen(
      (uri) {
        if (kDebugMode) {
          debugPrint('[DeepLinkService] Received incoming link: $uri');
        }
        final destination = parseUri(uri);
        if (destination != null) {
          navigateToDestination(destination);
        }
      },
      onError: (err) {
        if (kDebugMode) {
          debugPrint('[DeepLinkService] Error in link stream: $err');
        }
      },
    );
  }

  /// Called after splash screen / initial auth finishes to process any queued cold-start link.
  Future<void> processPendingDeepLink() async {
    if (_pendingDestination != null) {
      final destination = _pendingDestination!;
      _pendingDestination = null;
      await navigateToDestination(destination);
    }
  }

  /// Navigates to the resolved destination.
  Future<void> navigateToDestination(DeepLinkDestination destination) async {
    if (_ref == null || _isNavigating) return;
    _isNavigating = true;

    try {
      final navState = navigatorKey.currentState;
      if (navState == null) {
        _pendingDestination = destination;
        return;
      }

      if (destination.type == DeepLinkType.pin) {
        final pin = await _ref!
            .read(pinsProvider.notifier)
            .fetchPinById(destination.id);

        if (pin != null && navState.mounted) {
          await PinNavigationController.instance.openPin(
            navState.context,
            pin,
            heroTag: 'deeplink-${pin.id}',
            enableHero: false,
            startNewSession: true,
            navigatorOverride: navState,
          );
        } else if (navState.mounted) {
          ScaffoldMessenger.of(navState.context).showSnackBar(
            const SnackBar(
              content: Text('Pin not found or removed.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else if (destination.type == DeepLinkType.album) {
        final album = await _ref!
            .read(albumsProvider.notifier)
            .fetchAlbumById(destination.id);

        if (album != null && navState.mounted) {
          navState.push(
            MaterialPageRoute(
              builder: (_) => AlbumDetailScreen(album: album),
            ),
          );
        } else if (navState.mounted) {
          ScaffoldMessenger.of(navState.context).showSnackBar(
            const SnackBar(
              content: Text('Album not found or removed.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[DeepLinkService] Navigation error: $e');
      }
    } finally {
      _isNavigating = false;
    }
  }

  void dispose() {
    _linkSubscription?.cancel();
    _linkSubscription = null;
  }
}
