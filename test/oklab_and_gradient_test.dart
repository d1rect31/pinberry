import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinberry/core/oklab_color.dart';
import 'package:pinberry/widgets/ui/screen_space_gradient.dart';

void main() {
  group('OklabColor & OklabGradient Tests', () {
    test('sRGB <-> OKLAB roundtrip is accurate within 1/255 channel error', () {
      const samples = [
        Color(0xFF000000),
        Color(0xFFFFFFFF),
        Color(0xFFE60023),
        Color(0xFF0052D4),
        Color(0xFF00F260),
        Color(0xFFFFAA00),
        Color(0xFF7B2CBF),
      ];

      for (final color in samples) {
        final lab = OklabColor.fromColor(color);
        final back = lab.toColor();
        expect((back.r - color.r).abs(), lessThanOrEqualTo(1 / 255 + 1e-4));
        expect((back.g - color.g).abs(), lessThanOrEqualTo(1 / 255 + 1e-4));
        expect((back.b - color.b).abs(), lessThanOrEqualTo(1 / 255 + 1e-4));
        expect((back.a - color.a).abs(), lessThanOrEqualTo(1e-4));
      }
    });

    test('Complementary color midpoint avoids muddy dark grey dip', () {
      const blue = Color(0xFF0055FF);
      const amber = Color(0xFFFFAA00);

      final srgbMid = Color.lerp(blue, amber, 0.5)!;
      final oklabMid = OklabColor.lerpColor(blue, amber, 0.5);

      // OKLAB preserves perceptual lightness smoothly between endpoints
      final blueL = OklabColor.fromColor(blue).l;
      final amberL = OklabColor.fromColor(amber).l;
      final expectedL = (blueL + amberL) / 2;
      final oklabMidL = OklabColor.fromColor(oklabMid).l;
      final srgbMidL = OklabColor.fromColor(srgbMid).l;

      expect((oklabMidL - expectedL).abs(), lessThan(0.02));
      // OKLAB midpoint should stay at least as luminous / closer to perceptual mean than sRGB
      expect((oklabMidL - expectedL).abs(), lessThanOrEqualTo((srgbMidL - expectedL).abs() + 0.01));
    });

    test('OklabGradient.linear produces monotonic stops and preserves endpoints', () {
      final grad = OklabGradient.linear(
        colors: const [Color(0xFF0052D4), Color(0xFFFFAA00)],
        stepsPerSegment: 8,
      );

      expect(grad.colors.length, 9);
      expect(grad.stops!.length, 9);
      expect(grad.colors.first, const Color(0xFF0052D4));
      expect(grad.colors.last, const Color(0xFFFFAA00));
      for (var i = 1; i < grad.stops!.length; i++) {
        expect(grad.stops![i], greaterThan(grad.stops![i - 1]));
      }
    });

    test('OklabGradient.linear handles multi-color and single-color lists', () {
      final single = OklabGradient.linear(colors: const [Color(0xFF10B981)]);
      expect(single.colors, const [Color(0xFF10B981), Color(0xFF10B981)]);
      expect(single.stops, const [0.0, 1.0]);

      final multi = OklabGradient.linear(
        colors: const [Color(0xFF0052D4), Color(0xFF4364F7), Color(0xFF6FB1FC)],
        stepsPerSegment: 4,
      );
      expect(multi.colors.length, 9);
      expect(multi.stops!.first, 0.0);
      expect(multi.stops!.last, 1.0);
    });

    test('readableOnColor chooses dark ink on bright fills and white on dark fills', () {
      expect(readableOnColor(const Color(0xFFE60023)), Colors.white);
      expect(readableOnColor(const Color(0xFF0052D4)), Colors.white);
      expect(readableOnColor(const Color(0xFFFFC107)), const Color(0xFF12161F));
      expect(readableOnColor(const Color(0xFF00F260)), const Color(0xFF12161F));
    });
  });

  group('ScreenSpaceGradient Widget Tests', () {
    testWidgets('ScreenSpaceGradientBox and Mask render inside ListView and handle scrolling', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: ListView.builder(
                controller: controller,
                itemCount: 20,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ScreenSpaceGradientBox(
                        borderRadius: BorderRadius.circular(12),
                        gradientOverride: OklabGradient.linear(
                          colors: const [Color(0xFF0052D4), Color(0xFF00F260)],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('Item $index'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ScreenSpaceGradientMask(
                        gradientOverride: OklabGradient.linear(
                          colors: const [Color(0xFFE60023), Color(0xFFFFAA00)],
                        ),
                        child: const Icon(Icons.favorite_rounded, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Item 0'), findsOneWidget);
      controller.jumpTo(400);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
