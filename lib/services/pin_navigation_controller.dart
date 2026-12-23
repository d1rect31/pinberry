import 'package:flutter/material.dart';

import '../models/pin_model.dart';
import '../screens/pin_detail_screen.dart';
import '../widgets/smart_pin_route.dart';

class _PinTrailEntry {
  final String pinId;
  final SmartPinPageRoute<dynamic> route;
  final int sessionId;

  const _PinTrailEntry({
    required this.pinId,
    required this.route,
    required this.sessionId,
  });
}

class _PinTrailObserver extends NavigatorObserver {
  final PinNavigationController _controller;

  _PinTrailObserver(this._controller);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _controller._onRouteRemoved(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    _controller._onRouteRemoved(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (oldRoute != null) {
      _controller._onRouteRemoved(oldRoute);
    }
  }
}

/// Manages the active pin exploration stack with:
/// 1. Automatic deduplication (`[Feed, A, B, C]` + open `A` -> `[Feed, B, C, A]`).
/// 2. Session depth tracking for morphing the top-left button into Return-to-Feed
///    at depth >= 2 while hardware Back / edge-swipe steps 1 unique pin back.
/// 3. Safe depth cap (20 unique pins) to bound memory & video decoders.
/// 4. One-tap `popToOrigin` that disables Hero flights for a calm exit back to Feed.
class PinNavigationController {
  PinNavigationController._() {
    routeObserver = _PinTrailObserver(this);
  }

  static final PinNavigationController instance = PinNavigationController._();
  static const int maxTrailDepth = 20;

  late final NavigatorObserver routeObserver;
  final List<_PinTrailEntry> _trail = [];
  int _sessionCounter = 0;
  int _heroNonce = 0;

  /// Number of contiguous pin detail routes belonging to the current session.
  int get currentSessionDepth {
    if (_trail.isEmpty) return 0;
    final activeSession = _trail.last.sessionId;
    var count = 0;
    for (var i = _trail.length - 1; i >= 0; i--) {
      if (_trail[i].sessionId == activeSession) {
        count++;
      } else {
        break;
      }
    }
    return count;
  }

  /// Ordered pin IDs currently in the active session trail (oldest -> top).
  List<String> get currentSessionPinIds {
    if (_trail.isEmpty) return const [];
    final activeSession = _trail.last.sessionId;
    final ids = <String>[];
    for (var i = _trail.length - 1; i >= 0; i--) {
      if (_trail[i].sessionId == activeSession) {
        ids.add(_trail[i].pinId);
      } else {
        break;
      }
    }
    return ids.reversed.toList();
  }

  void _onRouteRemoved(Route<dynamic> route) {
    _trail.removeWhere((entry) => identical(entry.route, route));
  }

  @visibleForTesting
  void resetForTesting() {
    _trail.clear();
    _sessionCounter = 0;
    _heroNonce = 0;
  }

  /// Opens a pin using [SmartPinPageRoute] on the nearest [Navigator] (or [navigatorOverride]).
  /// Deduplicates any earlier occurrence of [pin.id] in the active exploration session.
  Future<void> openPin(
    BuildContext context,
    PinModel pin, {
    GlobalKey? sourceCardKey,
    String? heroTag,
    bool enableHero = true,
    bool startNewSession = false,
    NavigatorState? navigatorOverride,
    VoidCallback? onAlreadyTop,
  }) async {
    final navigator = navigatorOverride ?? Navigator.of(context);

    // If tapping the exact pin already at the top of the active stack, just notify (e.g. scroll to top)
    if (!startNewSession &&
        _trail.isNotEmpty &&
        _trail.last.route.navigator == navigator &&
        _trail.last.pinId == pin.id) {
      onAlreadyTop?.call();
      return;
    }

    // Determine active session ID: reuse if current top of this navigator is already a pin route
    final bool hasActiveSession = !startNewSession &&
        _trail.isNotEmpty &&
        _trail.last.route.isCurrent &&
        _trail.last.route.navigator == navigator;

    final int sessionId =
        hasActiveSession ? _trail.last.sessionId : ++_sessionCounter;

    // Collect existing entries in this session
    final sessionEntries = _trail
        .where((e) => e.sessionId == sessionId && e.route.navigator == navigator)
        .toList();

    // Deduplicate earlier occurrence of the same pin without touching recommendations
    final existingDuplicate =
        sessionEntries.where((e) => e.pinId == pin.id).toList();
    for (final dup in existingDuplicate) {
      dup.route.canHeroReturn.value = false;
      _trail.remove(dup);
      if (dup.route.isActive) {
        navigator.removeRoute(dup.route);
      }
    }

    // Enforce depth cap by removing oldest middle entry in this session
    final remainingSession = _trail
        .where((e) => e.sessionId == sessionId && e.route.navigator == navigator)
        .toList();
    if (remainingSession.length >= maxTrailDepth) {
      final oldest = remainingSession.first;
      oldest.route.canHeroReturn.value = false;
      _trail.remove(oldest);
      if (oldest.route.isActive) {
        navigator.removeRoute(oldest.route);
      }
    }

    final nextDepth = _trail
            .where((e) =>
                e.sessionId == sessionId && e.route.navigator == navigator)
            .length +
        1;

    final effectiveHeroTag = heroTag ?? 'pin-hero-${_heroNonce++}-${pin.id}';
    final effectiveHeroEnabled = enableHero && !pin.isVideo;

    final route = SmartPinPageRoute<void>(
      pin: pin,
      heroTag: effectiveHeroTag,
      sourceCardKey: sourceCardKey,
      initialHeroEnabled: effectiveHeroEnabled,
      sessionId: sessionId,
      trailDepth: nextDepth,
      builder: (ctx, smartRoute) => PinDetailScreen(
        pin: pin,
        heroTag: effectiveHeroTag,
        enableHero: effectiveHeroEnabled,
        smartRoute: smartRoute,
        trailDepth: nextDepth,
      ),
    );

    _trail.add(
      _PinTrailEntry(pinId: pin.id, route: route, sessionId: sessionId),
    );

    await navigator.push(route);
  }

  /// Jumps directly back to the origin screen (Feed / Album / Favourites)
  /// with a single calm preset exit transition (disabling Hero flights).
  void popToOrigin(BuildContext context, {NavigatorState? navigatorOverride}) {
    final navigator = navigatorOverride ?? Navigator.of(context);
    if (_trail.isEmpty) {
      navigator.maybePop();
      return;
    }

    final activeSession = _trail.last.sessionId;
    final sessionRoutes = <SmartPinPageRoute<dynamic>>[];
    for (var i = _trail.length - 1; i >= 0; i--) {
      final entry = _trail[i];
      if (entry.sessionId == activeSession &&
          entry.route.navigator == navigator) {
        sessionRoutes.add(entry.route);
      } else {
        break;
      }
    }

    if (sessionRoutes.isEmpty) {
      navigator.maybePop();
      return;
    }

    // Top route exits visibly with preset transition (no wild Hero flight)
    final topRoute = sessionRoutes.first;
    topRoute.canHeroReturn.value = false;

    // Quietly remove intermediate routes beneath the top route
    for (var i = 1; i < sessionRoutes.length; i++) {
      final intermediate = sessionRoutes[i];
      intermediate.canHeroReturn.value = false;
      _trail.removeWhere((e) => identical(e.route, intermediate));
      if (intermediate.isActive) {
        navigator.removeRoute(intermediate);
      }
    }

    if (topRoute.isActive) {
      navigator.pop();
    }
  }
}
