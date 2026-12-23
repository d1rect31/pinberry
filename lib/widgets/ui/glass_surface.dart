import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/app_dimensions.dart';
import '../../core/theme.dart';

/// Border styling for real-glass frosted surfaces.
enum GlassBorderStyle {
  /// Directional top-to-bottom specular gradient hairline mimicking real glass edges.
  gradient,

  /// Pure borderless frosted glass.
  none,
}

/// Propagates a route or reveal transition [Animation] so descendant glass
/// surfaces animate their `ImageFilter.blur` sigma (`0 -> targetSigma`)
/// separately from surface tint, outline, and content opacity — avoiding the
/// crisp-then-pop `BackdropFilter` + `Opacity` compositing glitch.
class GlassTransitionScope extends InheritedWidget {
  final Animation<double> animation;

  const GlassTransitionScope({
    super.key,
    required this.animation,
    required super.child,
  });

  static Animation<double>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<GlassTransitionScope>()
        ?.animation;
  }

  @override
  bool updateShouldNotify(covariant GlassTransitionScope oldWidget) {
    return oldWidget.animation != animation;
  }
}

/// Single-pass painter that draws a crisp directional hairline gradient border
/// mimicking light catching the upper bevel of a glass pane.
class _GlassGradientBorderPainter extends CustomPainter {
  static const double _strokeWidth = 1.0;

  final BorderRadius borderRadius;
  final BoxShape shape;
  final bool isDark;
  final double opacity;

  const _GlassGradientBorderPainter({
    required this.borderRadius,
    required this.shape,
    required this.isDark,
    required this.opacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || opacity <= 0.01) return;

    final rect = Offset.zero & size;
    final colors = isDark
        ? [
            Colors.white.withValues(alpha: 0.24 * opacity),
            Colors.white.withValues(alpha: 0.08 * opacity),
            Colors.white.withValues(alpha: 0.02 * opacity),
          ]
        : [
            Colors.white.withValues(alpha: 0.85 * opacity),
            Colors.white.withValues(alpha: 0.30 * opacity),
            Colors.black.withValues(alpha: 0.07 * opacity),
          ];

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..isAntiAlias = true
      ..shader = LinearGradient(
        begin: const Alignment(-0.35, -1.0),
        end: const Alignment(0.35, 1.0),
        colors: colors,
        stops: const [0.0, 0.45, 1.0],
      ).createShader(rect);

    const inset = _strokeWidth / 2;
    if (shape == BoxShape.circle) {
      final diameter = size.shortestSide;
      final circleRect = Rect.fromCenter(
        center: rect.center,
        width: diameter,
        height: diameter,
      ).deflate(inset);
      canvas.drawOval(circleRect, paint);
    } else {
      canvas.drawRRect(borderRadius.toRRect(rect).deflate(inset), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GlassGradientBorderPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.shape != shape ||
        oldDelegate.isDark != isDark ||
        oldDelegate.opacity != opacity;
  }
}

/// Real-glass frosted surface with a directional gradient outline and blur-safe
/// transitions (animating blur sigma `0 -> targetSigma` independently of
/// tint, outline, and child opacity — never wrapping [BackdropFilter] in [Opacity]).
class GlassSurface extends StatelessWidget {
  final Widget child;
  final BorderRadius? borderRadius;
  final BoxShape shape;
  final EdgeInsetsGeometry? padding;
  final double blurSigma;
  final double? opacity;
  final GlassBorderStyle borderStyle;
  final bool showSpecularTop;
  final bool showShadow;
  final Color? tintColor;
  final double? transitionProgress;
  final bool listenToTransitionScope;
  final bool useBackdropGroup;

  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.padding,
    this.blurSigma = 12.0,
    this.opacity,
    this.borderStyle = GlassBorderStyle.gradient,
    this.showSpecularTop = true,
    this.showShadow = false,
    this.tintColor,
    this.transitionProgress,
    this.listenToTransitionScope = true,
    this.useBackdropGroup = false,
  });

  Widget _buildAtProgress(BuildContext context, double rawT) {
    final t = rawT.clamp(0.0, 1.0);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveOpacity = opacity ?? (isDark ? 0.78 : 0.84);
    final baseColor = tintColor ?? AppPalette.surface(isDark);
    final effectiveRadius = borderRadius ?? AppDimensions.cardBorderRadius;
    final effectiveSigma = blurSigma * t;

    final content = t < 0.999 ? Opacity(opacity: t, child: child) : child;

    Widget surface = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: baseColor.withValues(alpha: effectiveOpacity * t),
        shape: shape,
        borderRadius: shape == BoxShape.circle ? null : effectiveRadius,
        gradient: showSpecularTop && t > 0.01
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: (isDark ? 0.05 : 0.30) * t),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.35],
              )
            : null,
      ),
      child: content,
    );

    if (borderStyle == GlassBorderStyle.gradient && t > 0.01) {
      surface = CustomPaint(
        foregroundPainter: _GlassGradientBorderPainter(
          borderRadius: effectiveRadius,
          shape: shape,
          isDark: isDark,
          opacity: t,
        ),
        child: surface,
      );
    }

    if (effectiveSigma >= 0.05) {
      final filter = ImageFilter.blur(
        sigmaX: effectiveSigma,
        sigmaY: effectiveSigma,
      );
      surface = useBackdropGroup
          ? BackdropFilter.grouped(filter: filter, child: surface)
          : BackdropFilter(filter: filter, child: surface);
    }

    final clipped = shape == BoxShape.circle
        ? ClipOval(child: surface)
        : ClipRRect(borderRadius: effectiveRadius, child: surface);

    if (!showShadow || t <= 0.01) return clipped;

    return DecoratedBox(
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: shape == BoxShape.circle ? null : effectiveRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: (isDark ? 0.28 : 0.07) * t),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: clipped,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (transitionProgress != null) {
      return _buildAtProgress(context, transitionProgress!);
    }

    if (listenToTransitionScope) {
      final scopeAnim = GlassTransitionScope.maybeOf(context);
      if (scopeAnim != null) {
        return AnimatedBuilder(
          animation: scopeAnim,
          builder: (context, _) => _buildAtProgress(context, scopeAnim.value),
        );
      }
    }

    return _buildAtProgress(context, 1.0);
  }
}

/// Implicitly animates a [GlassSurface] between hidden (`progress = 0`) and
/// visible (`progress = 1`) by ramping blur sigma, fill, outline, and content
/// opacity independently (never wrapping [BackdropFilter] in [AnimatedOpacity]).
class AnimatedGlassSurface extends ImplicitlyAnimatedWidget {
  final bool visible;
  final Widget child;
  final BorderRadius? borderRadius;
  final BoxShape shape;
  final EdgeInsetsGeometry? padding;
  final double blurSigma;
  final double? opacity;
  final GlassBorderStyle borderStyle;
  final bool showSpecularTop;
  final bool showShadow;
  final Color? tintColor;
  final bool useBackdropGroup;

  const AnimatedGlassSurface({
    super.key,
    required this.visible,
    required this.child,
    super.duration = AppMotion.medium,
    super.curve = AppMotion.curve,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.padding,
    this.blurSigma = 12.0,
    this.opacity,
    this.borderStyle = GlassBorderStyle.gradient,
    this.showSpecularTop = true,
    this.showShadow = false,
    this.tintColor,
    this.useBackdropGroup = false,
  });

  @override
  AnimatedWidgetBaseState<AnimatedGlassSurface> createState() =>
      _AnimatedGlassSurfaceState();
}

class _AnimatedGlassSurfaceState
    extends AnimatedWidgetBaseState<AnimatedGlassSurface> {
  Tween<double>? _progress;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _progress = visitor(
      _progress,
      widget.visible ? 1.0 : 0.0,
      (dynamic value) => Tween<double>(begin: value as double),
    ) as Tween<double>?;
  }

  @override
  Widget build(BuildContext context) {
    final t = _progress?.evaluate(animation) ?? (widget.visible ? 1.0 : 0.0);
    return GlassSurface(
      borderRadius: widget.borderRadius,
      shape: widget.shape,
      padding: widget.padding,
      blurSigma: widget.blurSigma,
      opacity: widget.opacity,
      borderStyle: widget.borderStyle,
      showSpecularTop: widget.showSpecularTop,
      showShadow: widget.showShadow,
      tintColor: widget.tintColor,
      transitionProgress: t,
      listenToTransitionScope: false,
      useBackdropGroup: widget.useBackdropGroup,
      child: widget.child,
    );
  }
}

/// Telegram-style translucent frosted app bar that sits smoothly over scrolling
/// content (`extendBodyBehindAppBar: true`) without a heavy constant bottom line.
class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? title;
  final Widget? leading;
  final List<Widget>? actions;
  final bool centerTitle;
  final double titleSpacing;
  final double height;
  final bool showBottomBorder;
  final double blurSigma;
  final bool useBackdropGroup;
  final bool listenToTransitionScope;

  const GlassAppBar({
    super.key,
    this.title,
    this.leading,
    this.actions,
    this.centerTitle = true,
    this.titleSpacing = 16.0,
    this.height = AppDimensions.appBarHeight,
    this.showBottomBorder = false,
    this.blurSigma = 14.0,
    this.useBackdropGroup = false,
    this.listenToTransitionScope = true,
  });

  @override
  Size get preferredSize => Size.fromHeight(height);

  Widget _buildAtProgress(BuildContext context, double rawT) {
    final t = rawT.clamp(0.0, 1.0);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topPadding = MediaQuery.paddingOf(context).top;
    final borderColor = AppPalette.border(isDark);
    final effectiveSigma = blurSigma * t;

    final toolbar = NavigationToolbar(
      leading: leading != null
          ? Padding(
              padding: const EdgeInsets.only(left: 4),
              child: leading,
            )
          : null,
      middle: title != null
          ? DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppPalette.textPrimary(isDark),
                letterSpacing: 0.0,
              ),
              child: title!,
            )
          : null,
      trailing: (actions != null && actions!.isNotEmpty)
          ? Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: actions!,
              ),
            )
          : null,
      centerMiddle: centerTitle,
      middleSpacing: titleSpacing,
    );

    final innerContent = t < 0.999 ? Opacity(opacity: t, child: toolbar) : toolbar;

    final container = Container(
      height: height + topPadding,
      padding: EdgeInsets.only(top: topPadding),
      decoration: BoxDecoration(
        color: AppPalette.surface(isDark)
            .withValues(alpha: (isDark ? 0.78 : 0.84) * t),
        border: showBottomBorder && t > 0.01
            ? Border(
                bottom: BorderSide(
                  color: borderColor.withValues(alpha: borderColor.a * t),
                  width: 0.75,
                ),
              )
            : null,
      ),
      child: innerContent,
    );

    if (effectiveSigma < 0.05) {
      return ClipRect(child: container);
    }

    final filter = ImageFilter.blur(
      sigmaX: effectiveSigma,
      sigmaY: effectiveSigma,
    );
    return ClipRect(
      child: useBackdropGroup
          ? BackdropFilter.grouped(filter: filter, child: container)
          : BackdropFilter(filter: filter, child: container),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (listenToTransitionScope) {
      final scopeAnim = GlassTransitionScope.maybeOf(context);
      if (scopeAnim != null) {
        return AnimatedBuilder(
          animation: scopeAnim,
          builder: (context, _) => _buildAtProgress(context, scopeAnim.value),
        );
      }
    }
    return _buildAtProgress(context, 1.0);
  }
}

/// Uniform 40×40 circular frosted control button with directional glass outline
/// and subtle press scale.
class GlassIconButton extends StatefulWidget {
  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? tintColor;
  final double size;
  final double blurSigma;
  final GlassBorderStyle borderStyle;
  final bool showShadow;
  final bool useBackdropGroup;

  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.tintColor,
    this.size = 40.0,
    this.blurSigma = 12.0,
    this.borderStyle = GlassBorderStyle.gradient,
    this.showShadow = false,
    this.useBackdropGroup = false,
  });

  @override
  State<GlassIconButton> createState() => _GlassIconButtonState();
}

class _GlassIconButtonState extends State<GlassIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final button = GestureDetector(
      onTapDown: widget.onPressed != null
          ? (_) => setState(() => _pressed = true)
          : null,
      onTapUp: widget.onPressed != null
          ? (_) => setState(() => _pressed = false)
          : null,
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: GlassSurface(
            shape: BoxShape.circle,
            tintColor: widget.tintColor,
            blurSigma: widget.blurSigma,
            borderStyle: widget.borderStyle,
            showShadow: widget.showShadow,
            useBackdropGroup: widget.useBackdropGroup,
            child: Center(
              child: IconTheme.merge(
                data: IconThemeData(
                  size: AppDimensions.iconStandard,
                  color: AppPalette.textPrimary(isDark),
                ),
                child: widget.icon,
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      return Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}

/// Horizontal frosted glass pill that groups multiple compact icon actions
/// behind a SINGLE shared [BackdropFilter] pass and directional glass outline.
class GlassActionPill extends StatelessWidget {
  final List<Widget> children;
  final double height;
  final double blurSigma;
  final EdgeInsetsGeometry padding;
  final bool showShadow;
  final bool useBackdropGroup;
  final GlassBorderStyle borderStyle;
  final Color? tintColor;

  const GlassActionPill({
    super.key,
    required this.children,
    this.height = 40.0,
    this.blurSigma = 12.0,
    this.padding = const EdgeInsets.symmetric(horizontal: 4),
    this.showShadow = true,
    this.useBackdropGroup = true,
    this.borderStyle = GlassBorderStyle.gradient,
    this.tintColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: height,
      child: GlassSurface(
        borderRadius: BorderRadius.circular(999),
        blurSigma: blurSigma,
        padding: padding,
        showShadow: showShadow,
        borderStyle: borderStyle,
        tintColor: tintColor,
        useBackdropGroup: useBackdropGroup,
        child: IconTheme.merge(
          data: IconThemeData(
            size: AppDimensions.iconStandard,
            color: AppPalette.textPrimary(isDark),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: children,
          ),
        ),
      ),
    );
  }
}
