import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Perceptually uniform OKLAB color representation using Björn Ottosson's
/// canonical sRGB <-> Linear RGB <-> OKLAB conversion equations.
class OklabColor {
  final double l;
  final double a;
  final double b;
  final double alpha;

  const OklabColor(this.l, this.a, this.b, [this.alpha = 1.0]);

  static double _srgbToLinear(double c) {
    return c <= 0.04045
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  static double _linearToSrgb(double c) {
    final clamped = c.clamp(0.0, 1.0);
    return clamped <= 0.0031308
        ? 12.92 * clamped
        : 1.055 * math.pow(clamped, 1.0 / 2.4).toDouble() - 0.055;
  }

  static double _cbrt(double x) {
    if (x == 0.0) return 0.0;
    return x > 0.0
        ? math.pow(x, 1.0 / 3.0).toDouble()
        : -math.pow(-x, 1.0 / 3.0).toDouble();
  }

  factory OklabColor.fromColor(Color color) {
    final r = _srgbToLinear(color.r);
    final g = _srgbToLinear(color.g);
    final b = _srgbToLinear(color.b);

    final l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
    final m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
    final s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;

    final l_ = _cbrt(l);
    final m_ = _cbrt(m);
    final s_ = _cbrt(s);

    return OklabColor(
      0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
      1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
      0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_,
      color.a,
    );
  }

  Color toColor() {
    final l_ = l + 0.3963377774 * a + 0.2158037573 * b;
    final m_ = l - 0.1055613458 * a - 0.0638541728 * b;
    final s_ = l - 0.0894841775 * a - 1.2914855480 * b;

    final l3 = l_ * l_ * l_;
    final m3 = m_ * m_ * m_;
    final s3 = s_ * s_ * s_;

    final lr = 4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3;
    final lg = -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3;
    final lb = -0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3;

    return Color.from(
      alpha: alpha.clamp(0.0, 1.0),
      red: _linearToSrgb(lr).clamp(0.0, 1.0),
      green: _linearToSrgb(lg).clamp(0.0, 1.0),
      blue: _linearToSrgb(lb).clamp(0.0, 1.0),
    );
  }

  static OklabColor lerp(OklabColor x, OklabColor y, double t) {
    final clampedT = t.clamp(0.0, 1.0);
    return OklabColor(
      x.l + (y.l - x.l) * clampedT,
      x.a + (y.a - x.a) * clampedT,
      x.b + (y.b - x.b) * clampedT,
      x.alpha + (y.alpha - x.alpha) * clampedT,
    );
  }

  static Color lerpColor(Color a, Color b, double t) {
    return lerp(OklabColor.fromColor(a), OklabColor.fromColor(b), t).toColor();
  }
}

/// Helper for generating perceptually smooth OKLAB-interpolated gradients
/// that avoid muddy grey midpoints between complementary hues.
class OklabGradient {
  OklabGradient._();

  static const int _maxCacheEntries = 32;
  static final Map<String, LinearGradient> _cache = <String, LinearGradient>{};

  static LinearGradient linear({
    required List<Color> colors,
    AlignmentGeometry begin = Alignment.topLeft,
    AlignmentGeometry end = Alignment.bottomRight,
    int stepsPerSegment = 8,
    TileMode tileMode = TileMode.clamp,
  }) {
    if (colors.isEmpty) {
      return LinearGradient(
        begin: begin,
        end: end,
        colors: const [Colors.transparent, Colors.transparent],
        tileMode: tileMode,
      );
    }

    final safeSteps = stepsPerSegment < 1 ? 1 : stepsPerSegment;
    final keyBuffer = StringBuffer()
      ..write(begin)
      ..write('|')
      ..write(end)
      ..write('|')
      ..write(safeSteps)
      ..write('|')
      ..write(tileMode.index);
    for (final c in colors) {
      keyBuffer
        ..write('|')
        ..write(c.toARGB32());
    }
    final cacheKey = keyBuffer.toString();

    final cached = _cache[cacheKey];
    if (cached != null) return cached;

    final LinearGradient result;
    if (colors.length == 1) {
      result = LinearGradient(
        begin: begin,
        end: end,
        colors: [colors.first, colors.first],
        stops: const [0.0, 1.0],
        tileMode: tileMode,
      );
    } else {
      final segments = colors.length - 1;
      final totalSamples = segments * safeSteps;
      final sampledColors = <Color>[];
      final sampledStops = <double>[];

      for (var s = 0; s < segments; s++) {
        final startColor = colors[s];
        final endColor = colors[s + 1];
        final startLab = OklabColor.fromColor(startColor);
        final endLab = OklabColor.fromColor(endColor);

        for (var i = 0; i < safeSteps; i++) {
          final t = i / safeSteps;
          if (i == 0) {
            sampledColors.add(startColor);
          } else {
            sampledColors.add(OklabColor.lerp(startLab, endLab, t).toColor());
          }
          sampledStops.add((s * safeSteps + i) / totalSamples);
        }
      }

      sampledColors.add(colors.last);
      sampledStops.add(1.0);

      result = LinearGradient(
        begin: begin,
        end: end,
        colors: sampledColors,
        stops: sampledStops,
        tileMode: tileMode,
      );
    }

    if (_cache.length >= _maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    _cache[cacheKey] = result;
    return result;
  }
}

/// Returns a high-contrast foreground color (dark ink or white) for a given fill.
Color readableOnColor(Color background) {
  return background.computeLuminance() > 0.55
      ? const Color(0xFF12161F)
      : Colors.white;
}
