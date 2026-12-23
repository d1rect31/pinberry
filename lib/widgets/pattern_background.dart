import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/theme_provider.dart';

/// A subtle Telegram-style seamless pattern background widget.
///
/// Features:
/// 1. Sits directly above the base scaffold background color.
/// 2. Masked with a corner-to-corner linear gradient (`Alignment.topLeft` to `Alignment.bottomRight`)
///    using the app's current `primaryColor` and `secondaryColor` from [ThemeProvider].
/// 3. Intentionally ignores [ThemeState.isGradientEnabled]—always using the gradient
///    because doodle pattern textures require a color gradient to look vibrant and premium.
/// 4. Repeated indefinitely (`ImageRepeat.repeat`) with subtle 5–10% opacity (default 8% / 0.08).
class PatternBackground extends ConsumerWidget {
  /// Optional foreground content to render above the pattern background.
  final Widget? child;

  /// Opacity of the pattern overlay (defaults to [ThemeState.patternOpacity], typically 0.08).
  final double? opacity;

  /// Tile scale factor for the seamless doodle asset (defaults to 2.0).
  final double scale;

  /// Whether the pattern is enabled (defaults to [ThemeState.isPatternEnabled]).
  final bool? isEnabled;

  const PatternBackground({
    super.key,
    this.child,
    this.opacity,
    this.scale = 2.0,
    this.isEnabled,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final themeState = ref.watch(themeProvider);

    final enabled = isEnabled ?? themeState.isPatternEnabled;
    final effectiveOpacity =
        (opacity ?? themeState.patternOpacity).clamp(0.0, 1.0);

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. Base scaffold background layer
        ColoredBox(
          color: theme.scaffoldBackgroundColor,
        ),

        // 2. Telegram-style doodle pattern overlay (isolated in a RepaintBoundary
        // so scrolling foreground content never rasterizes Opacity + ShaderMask again)
        if (enabled && effectiveOpacity > 0)
          Positioned.fill(
            child: RepaintBoundary(
              child: IgnorePointer(
                child: Opacity(
                  opacity: effectiveOpacity,
                  child: ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: (Rect bounds) {
                      // Corner-to-corner OKLAB gradient from top-left to bottom-right
                      // Always blends primary & secondary theme colors (ignores gradient switch)
                      return themeState.patternGradient.createShader(bounds);
                    },
                    child: Image.asset(
                      'assets/images/pb_bg.png',
                      repeat: ImageRepeat.repeat,
                      alignment: Alignment.topLeft,
                      scale: scale,
                      width: double.infinity,
                      height: double.infinity,
                      errorBuilder: (_, _, _) => const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // 3. Foreground content
        ?child,
      ],
    );
  }
}
