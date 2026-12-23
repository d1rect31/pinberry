import 'package:flutter/material.dart';

import '../models/pin_model.dart';
import 'ui/glass_surface.dart';

/// Custom page route for [PinDetailScreen] that gates Hero return animations
/// by scroll offset, source card visibility, and screen-space travel distance.
///
/// When the Hero flight would look chaotic (scrolled deep into comments/related,
/// source card off-screen/clipped, travel > 50% viewport height, or jumping
/// straight back to the origin feed), it cleanly falls back to a calm preset
/// fade + subtle scale + downward settle transition.
class SmartPinPageRoute<T> extends PageRoute<T> {
  static const Curve unifiedCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const double maxHeroScrollOffset = 96.0;
  static const double maxHeroDistanceRatio = 0.50;
  static const double minSourceVisibilityRatio = 0.50;

  final PinModel pin;
  final String heroTag;
  final GlobalKey? sourceCardKey;
  final bool initialHeroEnabled;
  final int sessionId;
  final int trailDepth;
  final ValueNotifier<bool> canHeroReturn;
  final Widget Function(BuildContext context, SmartPinPageRoute<T> route)
      _builder;

  SmartPinPageRoute({
    required this.pin,
    required this.heroTag,
    this.sourceCardKey,
    this.initialHeroEnabled = true,
    required this.sessionId,
    required this.trailDepth,
    required this._builder,
    super.settings,
  }) : canHeroReturn = ValueNotifier<bool>(initialHeroEnabled);

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 240);

  /// Pure helper deciding whether returning via a Hero animation will look clean
  /// or should override to the default preset exit transition.
  static bool evaluateHeroReturn({
    required bool initialHeroEnabled,
    required bool isOriginJump,
    required double detailScrollOffset,
    required Rect? sourceRect,
    required Rect? detailMediaRect,
    required Size viewportSize,
  }) {
    if (!initialHeroEnabled || isOriginJump) return false;
    if (detailScrollOffset > maxHeroScrollOffset) return false;
    if (sourceRect == null || sourceRect.isEmpty || viewportSize.isEmpty) {
      return false;
    }

    final viewportRect = Rect.fromLTWH(
      0,
      0,
      viewportSize.width,
      viewportSize.height,
    );
    final visible = sourceRect.intersect(viewportRect);
    if (visible.isEmpty ||
        (visible.height / sourceRect.height) < minSourceVisibilityRatio) {
      return false;
    }

    final targetCenter = (detailMediaRect != null && !detailMediaRect.isEmpty)
        ? detailMediaRect.center
        : Offset(viewportSize.width / 2, viewportSize.height * 0.30);

    final distance = (sourceRect.center - targetCenter).distance;
    return distance <= viewportSize.height * maxHeroDistanceRatio;
  }

  Rect? _rectForKey(GlobalKey? key) {
    final ctx = key?.currentContext;
    if (ctx == null || !ctx.mounted) return null;
    final renderObj = ctx.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.attached || !renderObj.hasSize) {
      return null;
    }
    try {
      final topLeft = renderObj.localToGlobal(Offset.zero);
      return topLeft & renderObj.size;
    } catch (_) {
      return null;
    }
  }

  /// Updates [canHeroReturn] reactively based on current scroll and geometry.
  void updateHeroGate({
    required double detailScrollOffset,
    GlobalKey? detailMediaKey,
    required Size viewportSize,
    bool forceDisable = false,
  }) {
    if (forceDisable) {
      if (canHeroReturn.value) {
        canHeroReturn.value = false;
      }
      return;
    }

    final allowed = evaluateHeroReturn(
      initialHeroEnabled: initialHeroEnabled,
      isOriginJump: false,
      detailScrollOffset: detailScrollOffset,
      sourceRect: _rectForKey(sourceCardKey),
      detailMediaRect: _rectForKey(detailMediaKey),
      viewportSize: viewportSize,
    );

    if (canHeroReturn.value != allowed) {
      canHeroReturn.value = allowed;
    }
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return _builder(context, this);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: unifiedCurve);
    final isPoppingWithoutHero =
        animation.status == AnimationStatus.reverse && !canHeroReturn.value;

    // Never wrap the entire child in FadeTransition, because an Opacity ancestor
    // breaks descendant BackdropFilter blur compositing during push/pop.
    // GlassTransitionScope lets glass controls animate blur sigma 0 -> target
    // while PinDetailScreen fades its own non-glass canvas independently.
    final scoped = GlassTransitionScope(
      animation: curved,
      child: child,
    );

    if (isPoppingWithoutHero) {
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.03),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
          child: scoped,
        ),
      );
    }

    return scoped;
  }

  @override
  void dispose() {
    canHeroReturn.dispose();
    super.dispose();
  }
}
