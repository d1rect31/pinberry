import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/theme_provider.dart';

/// Paints a rounded rectangle or circle filled with the active theme's OKLAB
/// gradient mapped into **screen (viewport) coordinates**, matching Telegram's
/// continuous scrolling gradient effect.
///
/// Subscribes directly to the nearest ancestor [ScrollPosition] only when the
/// gradient is active and caches the compiled [ui.Shader] across frames.
class ScreenSpaceGradientBox extends ConsumerWidget {
  final Widget? child;
  final BorderRadius? borderRadius;
  final BoxShape shape;
  final bool enabled;
  final bool showSpecularHighlight;
  final Color? fallbackColor;
  final LinearGradient? gradientOverride;
  final List<BoxShadow>? boxShadow;

  const ScreenSpaceGradientBox({
    super.key,
    this.child,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.enabled = true,
    this.showSpecularHighlight = true,
    this.fallbackColor,
    this.gradientOverride,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeState = ref.watch(themeProvider);
    final viewportSize = MediaQuery.sizeOf(context);
    final scrollPosition = Scrollable.maybeOf(context)?.position;

    final useGradient =
        gradientOverride != null || (enabled && themeState.isGradientEnabled);
    final gradient = gradientOverride ?? themeState.activeGradient;
    final solidColor = fallbackColor ?? themeState.primaryColor;

    return _ScreenSpaceGradientBoxRender(
      gradient: useGradient ? gradient : null,
      solidColor: solidColor,
      viewportSize: viewportSize,
      scrollPosition: scrollPosition,
      borderRadius: borderRadius,
      shape: shape,
      showSpecularHighlight: showSpecularHighlight,
      boxShadow: boxShadow,
      child: child,
    );
  }
}

class _ScreenSpaceGradientBoxRender extends SingleChildRenderObjectWidget {
  final LinearGradient? gradient;
  final Color solidColor;
  final Size viewportSize;
  final ScrollPosition? scrollPosition;
  final BorderRadius? borderRadius;
  final BoxShape shape;
  final bool showSpecularHighlight;
  final List<BoxShadow>? boxShadow;

  const _ScreenSpaceGradientBoxRender({
    this.gradient,
    required this.solidColor,
    required this.viewportSize,
    required this.scrollPosition,
    required this.borderRadius,
    required this.shape,
    required this.showSpecularHighlight,
    required this.boxShadow,
    super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderScreenSpaceGradientBox(
      gradient: gradient,
      solidColor: solidColor,
      viewportSize: viewportSize,
      scrollPosition: scrollPosition,
      borderRadius: borderRadius,
      shape: shape,
      showSpecularHighlight: showSpecularHighlight,
      boxShadow: boxShadow,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderScreenSpaceGradientBox renderObject,
  ) {
    renderObject
      ..gradient = gradient
      ..solidColor = solidColor
      ..viewportSize = viewportSize
      ..scrollPosition = scrollPosition
      ..borderRadius = borderRadius
      ..shape = shape
      ..showSpecularHighlight = showSpecularHighlight
      ..boxShadow = boxShadow;
  }
}

class _RenderScreenSpaceGradientBox extends RenderProxyBox {
  _RenderScreenSpaceGradientBox({
    required this._gradient,
    required this._solidColor,
    required this._viewportSize,
    required this._scrollPosition,
    required this._borderRadius,
    required this._shape,
    required this._showSpecularHighlight,
    required this._boxShadow,
  });

  bool _isListeningToScroll = false;
  Rect? _lastScreenRect;
  LinearGradient? _lastShaderGradient;
  ui.Shader? _cachedShader;

  Rect? _lastSpecularRect;
  ui.Shader? _cachedSpecularShader;

  void _syncScrollListener() {
    final shouldListen = attached && _gradient != null && _scrollPosition != null;
    if (shouldListen && !_isListeningToScroll) {
      _scrollPosition!.addListener(markNeedsPaint);
      _isListeningToScroll = true;
    } else if (!shouldListen && _isListeningToScroll) {
      _scrollPosition?.removeListener(markNeedsPaint);
      _isListeningToScroll = false;
    }
  }

  LinearGradient? _gradient;
  set gradient(LinearGradient? value) {
    if (_gradient == value) return;
    _gradient = value;
    _syncScrollListener();
    markNeedsPaint();
  }

  Color _solidColor;
  set solidColor(Color value) {
    if (_solidColor == value) return;
    _solidColor = value;
    markNeedsPaint();
  }

  Size _viewportSize;
  set viewportSize(Size value) {
    if (_viewportSize == value) return;
    _viewportSize = value;
    markNeedsPaint();
  }

  ScrollPosition? _scrollPosition;
  set scrollPosition(ScrollPosition? value) {
    if (_scrollPosition == value) return;
    if (_isListeningToScroll) {
      _scrollPosition?.removeListener(markNeedsPaint);
      _isListeningToScroll = false;
    }
    _scrollPosition = value;
    _syncScrollListener();
    markNeedsPaint();
  }

  BorderRadius? _borderRadius;
  set borderRadius(BorderRadius? value) {
    if (_borderRadius == value) return;
    _borderRadius = value;
    markNeedsPaint();
  }

  BoxShape _shape;
  set shape(BoxShape value) {
    if (_shape == value) return;
    _shape = value;
    markNeedsPaint();
  }

  bool _showSpecularHighlight;
  set showSpecularHighlight(bool value) {
    if (_showSpecularHighlight == value) return;
    _showSpecularHighlight = value;
    markNeedsPaint();
  }

  List<BoxShadow>? _boxShadow;
  set boxShadow(List<BoxShadow>? value) {
    if (_boxShadow == value) return;
    _boxShadow = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _syncScrollListener();
  }

  @override
  void detach() {
    if (_isListeningToScroll) {
      _scrollPosition?.removeListener(markNeedsPaint);
      _isListeningToScroll = false;
    }
    super.detach();
  }

  ui.Shader _getShader(LinearGradient gradient, Rect screenRect) {
    if (_cachedShader == null ||
        _lastScreenRect != screenRect ||
        _lastShaderGradient != gradient) {
      _lastScreenRect = screenRect;
      _lastShaderGradient = gradient;
      _cachedShader = gradient.createShader(screenRect);
    }
    return _cachedShader!;
  }

  ui.Shader _getSpecularShader(Rect rect) {
    if (_cachedSpecularShader == null || _lastSpecularRect != rect) {
      _lastSpecularRect = rect;
      _cachedSpecularShader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.28),
          Colors.white.withValues(alpha: 0.06),
          Colors.white.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.35, 1.0],
      ).createShader(rect);
    }
    return _cachedSpecularShader!;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final paintRect = offset & size;
    if (paintRect.isEmpty) {
      super.paint(context, offset);
      return;
    }

    final canvas = context.canvas;
    final isCircle = _shape == BoxShape.circle;
    final circleRect = isCircle
        ? Rect.fromCenter(
            center: paintRect.center,
            width: paintRect.shortestSide,
            height: paintRect.shortestSide,
          )
        : Rect.zero;
    final rrect = (!isCircle && _borderRadius != null)
        ? _borderRadius!.toRRect(paintRect)
        : null;

    // Optional subtle neutral shadow
    if (_boxShadow != null && _boxShadow!.isNotEmpty) {
      for (final shadow in _boxShadow!) {
        final shadowPaint = shadow.toPaint();
        canvas.save();
        canvas.translate(shadow.offset.dx, shadow.offset.dy);
        if (isCircle) {
          final radius = paintRect.shortestSide / 2 + shadow.spreadRadius;
          canvas.drawCircle(paintRect.center, radius, shadowPaint);
        } else {
          final inflated = paintRect.inflate(shadow.spreadRadius);
          if (_borderRadius != null) {
            canvas.drawRRect(_borderRadius!.toRRect(inflated), shadowPaint);
          } else {
            canvas.drawRect(inflated, shadowPaint);
          }
        }
        canvas.restore();
      }
    }

    // Fill with screen-space OKLAB gradient or solid fallback (no Path/clipPath)
    final fillPaint = Paint()..isAntiAlias = true;
    final activeGradient = _gradient;
    if (activeGradient != null) {
      final globalTopLeft = attached ? localToGlobal(Offset.zero) : Offset.zero;
      final screenRect = (_viewportSize.width > 0 && _viewportSize.height > 0)
          ? Rect.fromLTWH(
              offset.dx - globalTopLeft.dx,
              offset.dy - globalTopLeft.dy,
              _viewportSize.width,
              _viewportSize.height,
            )
          : paintRect;
      fillPaint.shader = _getShader(activeGradient, screenRect);
    } else {
      fillPaint.color = _solidColor;
    }

    if (isCircle) {
      canvas.drawOval(circleRect, fillPaint);
    } else if (rrect != null) {
      canvas.drawRRect(rrect, fillPaint);
    } else {
      canvas.drawRect(paintRect, fillPaint);
    }

    // Subtle 1px directional specular edge stroked directly (zero clipPath)
    if (_showSpecularHighlight) {
      final highlightPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..isAntiAlias = true
        ..shader = _getSpecularShader(isCircle ? circleRect : paintRect);

      if (isCircle) {
        canvas.drawOval(circleRect.deflate(0.5), highlightPaint);
      } else if (rrect != null) {
        canvas.drawRRect(rrect.deflate(0.5), highlightPaint);
      } else {
        canvas.drawRect(paintRect.deflate(0.5), highlightPaint);
      }
    }

    super.paint(context, offset);
  }
}

/// Applies the active theme's screen-space OKLAB gradient (or solid accent color)
/// as a `BlendMode.srcIn` mask over icons, SVGs, rings, or text glyphs.
class ScreenSpaceGradientMask extends ConsumerWidget {
  final Widget child;
  final bool enabled;
  final LinearGradient? gradientOverride;

  const ScreenSpaceGradientMask({
    super.key,
    required this.child,
    this.enabled = true,
    this.gradientOverride,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeState = ref.watch(themeProvider);
    final viewportSize = MediaQuery.sizeOf(context);
    final scrollPosition = Scrollable.maybeOf(context)?.position;

    final useGradient =
        gradientOverride != null || (enabled && themeState.isGradientEnabled);
    final gradient = gradientOverride ?? themeState.activeGradient;

    return _ScreenSpaceGradientMaskRender(
      gradient: useGradient ? gradient : null,
      solidColor: themeState.primaryColor,
      viewportSize: viewportSize,
      scrollPosition: scrollPosition,
      child: child,
    );
  }
}

class _ScreenSpaceGradientMaskRender extends SingleChildRenderObjectWidget {
  final LinearGradient? gradient;
  final Color solidColor;
  final Size viewportSize;
  final ScrollPosition? scrollPosition;

  const _ScreenSpaceGradientMaskRender({
    required this.gradient,
    required this.solidColor,
    required this.viewportSize,
    required this.scrollPosition,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderScreenSpaceGradientMask(
      gradient: gradient,
      solidColor: solidColor,
      viewportSize: viewportSize,
      scrollPosition: scrollPosition,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderScreenSpaceGradientMask renderObject,
  ) {
    renderObject
      ..gradient = gradient
      ..solidColor = solidColor
      ..viewportSize = viewportSize
      ..scrollPosition = scrollPosition;
  }
}

class _RenderScreenSpaceGradientMask extends RenderProxyBox {
  _RenderScreenSpaceGradientMask({
    required this._gradient,
    required this._solidColor,
    required this._viewportSize,
    required this._scrollPosition,
  });

  bool _isListeningToScroll = false;
  Rect? _lastScreenRect;
  LinearGradient? _lastShaderGradient;
  ui.Shader? _cachedShader;

  void _syncScrollListener() {
    final shouldListen = attached && _gradient != null && _scrollPosition != null;
    if (shouldListen && !_isListeningToScroll) {
      _scrollPosition!.addListener(markNeedsPaint);
      _isListeningToScroll = true;
    } else if (!shouldListen && _isListeningToScroll) {
      _scrollPosition?.removeListener(markNeedsPaint);
      _isListeningToScroll = false;
    }
  }

  LinearGradient? _gradient;
  set gradient(LinearGradient? value) {
    if (_gradient == value) return;
    _gradient = value;
    _syncScrollListener();
    markNeedsPaint();
  }

  Color _solidColor;
  set solidColor(Color value) {
    if (_solidColor == value) return;
    _solidColor = value;
    markNeedsPaint();
  }

  Size _viewportSize;
  set viewportSize(Size value) {
    if (_viewportSize == value) return;
    _viewportSize = value;
    markNeedsPaint();
  }

  ScrollPosition? _scrollPosition;
  set scrollPosition(ScrollPosition? value) {
    if (_scrollPosition == value) return;
    if (_isListeningToScroll) {
      _scrollPosition?.removeListener(markNeedsPaint);
      _isListeningToScroll = false;
    }
    _scrollPosition = value;
    _syncScrollListener();
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _syncScrollListener();
  }

  @override
  void detach() {
    if (_isListeningToScroll) {
      _scrollPosition?.removeListener(markNeedsPaint);
      _isListeningToScroll = false;
    }
    super.detach();
  }

  ui.Shader _getShader(LinearGradient gradient, Rect screenRect) {
    if (_cachedShader == null ||
        _lastScreenRect != screenRect ||
        _lastShaderGradient != gradient) {
      _lastScreenRect = screenRect;
      _lastShaderGradient = gradient;
      _cachedShader = gradient.createShader(screenRect);
    }
    return _cachedShader!;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final bounds = offset & size;
    if (bounds.isEmpty || child == null) {
      super.paint(context, offset);
      return;
    }

    final canvas = context.canvas;
    final activeGradient = _gradient;
    final maskPaint = Paint()..blendMode = BlendMode.srcIn;

    if (activeGradient != null) {
      final globalTopLeft = attached ? localToGlobal(Offset.zero) : Offset.zero;
      final screenRect = (_viewportSize.width > 0 && _viewportSize.height > 0)
          ? Rect.fromLTWH(
              offset.dx - globalTopLeft.dx,
              offset.dy - globalTopLeft.dy,
              _viewportSize.width,
              _viewportSize.height,
            )
          : bounds;
      maskPaint.shader = _getShader(activeGradient, screenRect);
    } else {
      maskPaint.color = _solidColor;
    }

    canvas.saveLayer(bounds, Paint());
    super.paint(context, offset);
    canvas.drawRect(bounds, maskPaint);
    canvas.restore();
  }
}
