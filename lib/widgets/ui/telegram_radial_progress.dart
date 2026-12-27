import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Telegram-style spinning circular progress wheel whose arc grows smoothly
/// as [progress] moves from `0.0` to `1.0` (closing into a full circle at 100%).
class TelegramRadialProgress extends StatefulWidget {
  final double? progress;
  final double size;
  final double strokeWidth;
  final Color color;
  final Color? backdropColor;
  final VoidCallback? onCancel;

  const TelegramRadialProgress({
    super.key,
    this.progress,
    this.size = 52.0,
    this.strokeWidth = 2.6,
    this.color = Colors.white,
    this.backdropColor,
    this.onCancel,
  });

  @override
  State<TelegramRadialProgress> createState() => _TelegramRadialProgressState();
}

class _TelegramRadialProgressState extends State<TelegramRadialProgress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final targetProgress = (widget.progress ?? 0.0).clamp(0.0, 1.0);
    final effectiveBackdrop =
        widget.backdropColor ?? Colors.black.withValues(alpha: 0.48);

    final wheel = SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: effectiveBackdrop,
              shape: BoxShape.circle,
            ),
            child: SizedBox(width: widget.size, height: widget.size),
          ),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: targetProgress),
            duration: const Duration(milliseconds: 180),
            curve: AppMotion.curve,
            builder: (context, smoothProgress, _) => AnimatedBuilder(
              animation: _spinController,
              builder: (context, _) => CustomPaint(
                size: Size.square(widget.size),
                painter: _TelegramRadialPainter(
                  rotation: _spinController.value,
                  progress: smoothProgress,
                  strokeWidth: widget.strokeWidth,
                  color: widget.color,
                ),
              ),
            ),
          ),
          if (widget.onCancel != null)
            Icon(
              Icons.close_rounded,
              size: widget.size * 0.42,
              color: widget.color,
            ),
        ],
      ),
    );

    if (widget.onCancel == null) return wheel;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onCancel,
      child: wheel,
    );
  }
}

class _TelegramRadialPainter extends CustomPainter {
  final double rotation;
  final double progress;
  final double strokeWidth;
  final Color color;

  const _TelegramRadialPainter({
    required this.rotation,
    required this.progress,
    required this.strokeWidth,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final padding = strokeWidth + (size.shortestSide >= 40 ? 4.0 : 2.5);
    final radius = (size.shortestSide / 2) - padding;
    if (radius <= 0) return;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = color.withValues(alpha: 0.20)
      ..isAntiAlias = true;
    canvas.drawCircle(center, radius, trackPaint);

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color
      ..isAntiAlias = true;

    const twoPi = math.pi * 2;
    const minSweep = 0.14 * twoPi;
    final sweep = lerpDouble(minSweep, twoPi, progress.clamp(0.0, 1.0)) ?? minSweep;
    final startAngle = rotation * twoPi - math.pi / 2;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweep,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _TelegramRadialPainter old) =>
      old.rotation != rotation ||
      old.progress != progress ||
      old.strokeWidth != strokeWidth ||
      old.color != color;
}
