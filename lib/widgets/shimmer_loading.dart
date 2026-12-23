import 'package:flutter/material.dart';
import '../core/app_dimensions.dart';
import '../core/theme.dart';

class ShimmerBox extends StatefulWidget {
  final double width;
  final double height;
  final double? borderRadius;

  const ShimmerBox({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius,
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.3, end: 0.7).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = AppPalette.raised(isDark);
    final effectiveRadius = widget.borderRadius ?? AppDimensions.cardRadius;

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: baseColor.withValues(alpha: _animation.value),
            borderRadius: BorderRadius.circular(effectiveRadius),
          ),
        );
      },
    );
  }
}

class MasonryShimmerGrid extends StatelessWidget {
  const MasonryShimmerGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final heights = [180.0, 240.0, 160.0, 280.0, 200.0, 220.0];

    return Padding(
      padding: AppDimensions.gridFeedPadding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              children: [
                ShimmerBox(
                  width: double.infinity,
                  height: heights[0],
                  borderRadius: AppDimensions.pinRadius,
                ),
                const SizedBox(height: AppDimensions.gridFeedSpacing),
                ShimmerBox(
                  width: double.infinity,
                  height: heights[1],
                  borderRadius: AppDimensions.pinRadius,
                ),
                const SizedBox(height: AppDimensions.gridFeedSpacing),
                ShimmerBox(
                  width: double.infinity,
                  height: heights[2],
                  borderRadius: AppDimensions.pinRadius,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppDimensions.gridFeedSpacing),
          Expanded(
            child: Column(
              children: [
                ShimmerBox(
                  width: double.infinity,
                  height: heights[3],
                  borderRadius: AppDimensions.pinRadius,
                ),
                const SizedBox(height: AppDimensions.gridFeedSpacing),
                ShimmerBox(
                  width: double.infinity,
                  height: heights[4],
                  borderRadius: AppDimensions.pinRadius,
                ),
                const SizedBox(height: AppDimensions.gridFeedSpacing),
                ShimmerBox(
                  width: double.infinity,
                  height: heights[5],
                  borderRadius: AppDimensions.pinRadius,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
