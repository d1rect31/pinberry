import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinberry/core/app_strings.dart';
import 'package:pinberry/core/pocketbase_client.dart';
import 'package:pinberry/models/pin_model.dart';
import 'package:pinberry/services/pin_navigation_controller.dart';
import 'package:pinberry/widgets/smart_pin_route.dart';
import 'package:pocketbase/pocketbase.dart';

PinModel _makePin(String id) => PinModel(
  id: id,
  title: 'Pin $id',
  description: '',
  photo: '',
  userId: 'u1',
  created: DateTime(2026, 1, 1),
  updated: DateTime(2026, 1, 1),
);

void main() {
  setUpAll(() {
    PocketBaseService.initializeForTesting(PocketBase('http://127.0.0.1:8090'));
  });

  setUp(() {
    PinNavigationController.instance.resetForTesting();
    AppStrings.setLanguage(AppLanguage.en);
  });

  group('SmartPinPageRoute.evaluateHeroReturn Tests', () {
    const viewport = Size(400, 800);

    test('returns true when near top, source visible, and distance within 50%', () {
      final allowed = SmartPinPageRoute.evaluateHeroReturn(
        initialHeroEnabled: true,
        isOriginJump: false,
        detailScrollOffset: 24.0,
        sourceRect: const Rect.fromLTWH(20, 140, 170, 220),
        detailMediaRect: const Rect.fromLTWH(16, 80, 368, 360),
        viewportSize: viewport,
      );
      expect(allowed, isTrue);
    });

    test('returns false when detail screen scrolled past 96px threshold', () {
      final allowed = SmartPinPageRoute.evaluateHeroReturn(
        initialHeroEnabled: true,
        isOriginJump: false,
        detailScrollOffset: 120.0,
        sourceRect: const Rect.fromLTWH(20, 140, 170, 220),
        detailMediaRect: const Rect.fromLTWH(16, 80, 368, 360),
        viewportSize: viewport,
      );
      expect(allowed, isFalse);
    });

    test('returns false when source card is less than 50% visible in viewport', () {
      final allowed = SmartPinPageRoute.evaluateHeroReturn(
        initialHeroEnabled: true,
        isOriginJump: false,
        detailScrollOffset: 0.0,
        sourceRect: const Rect.fromLTWH(20, 720, 170, 220), // only 80/220 visible
        detailMediaRect: const Rect.fromLTWH(16, 80, 368, 360),
        viewportSize: viewport,
      );
      expect(allowed, isFalse);
    });

    test('returns false when travel distance exceeds 50% of viewport height', () {
      final allowed = SmartPinPageRoute.evaluateHeroReturn(
        initialHeroEnabled: true,
        isOriginJump: false,
        detailScrollOffset: 0.0,
        sourceRect: const Rect.fromLTWH(20, 560, 170, 200), // center ~ (105, 660)
        detailMediaRect: const Rect.fromLTWH(16, 20, 368, 320), // center ~ (200, 180) -> dist ~ 489 > 400
        viewportSize: viewport,
      );
      expect(allowed, isFalse);
    });

    test('returns false for origin jump or disabled hero', () {
      expect(
        SmartPinPageRoute.evaluateHeroReturn(
          initialHeroEnabled: true,
          isOriginJump: true,
          detailScrollOffset: 0.0,
          sourceRect: const Rect.fromLTWH(20, 140, 170, 220),
          detailMediaRect: const Rect.fromLTWH(16, 80, 368, 360),
          viewportSize: viewport,
        ),
        isFalse,
      );
      expect(
        SmartPinPageRoute.evaluateHeroReturn(
          initialHeroEnabled: false,
          isOriginJump: false,
          detailScrollOffset: 0.0,
          sourceRect: const Rect.fromLTWH(20, 140, 170, 220),
          detailMediaRect: const Rect.fromLTWH(16, 80, 368, 360),
          viewportSize: viewport,
        ),
        isFalse,
      );
    });
  });

  group('PinNavigationController Trail & Deduplication Tests', () {
    testWidgets('re-opening A from [A, B, C] deduplicates to [B, C, A] and pops uniquely', (tester) async {
      final navKey = GlobalKey<NavigatorState>();
      final controller = PinNavigationController.instance;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            navigatorKey: navKey,
            navigatorObservers: [controller.routeObserver],
            home: const Scaffold(body: Text('Origin Feed')),
          ),
        ),
      );

      final ctx = navKey.currentContext!;
      controller.openPin(ctx, _makePin('A'), enableHero: false);
      await tester.pumpAndSettle();
      expect(controller.currentSessionPinIds, ['A']);
      expect(controller.currentSessionDepth, 1);

      controller.openPin(ctx, _makePin('B'), enableHero: false);
      await tester.pumpAndSettle();
      expect(controller.currentSessionPinIds, ['A', 'B']);
      expect(controller.currentSessionDepth, 2);

      controller.openPin(ctx, _makePin('C'), enableHero: false);
      await tester.pumpAndSettle();
      expect(controller.currentSessionPinIds, ['A', 'B', 'C']);

      // Re-open A -> earlier A removed, A pushed on top
      controller.openPin(ctx, _makePin('A'), enableHero: false);
      await tester.pumpAndSettle();
      expect(controller.currentSessionPinIds, ['B', 'C', 'A']);
      expect(controller.currentSessionDepth, 3);

      // Step back one unique pin at a time: A -> C -> B -> Feed
      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(controller.currentSessionPinIds, ['B', 'C']);

      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(controller.currentSessionPinIds, ['B']);

      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(controller.currentSessionPinIds, isEmpty);
      expect(find.text('Origin Feed'), findsOneWidget);
    });

    testWidgets('popToOrigin jumps straight back to Feed in one transition', (tester) async {
      final navKey = GlobalKey<NavigatorState>();
      final controller = PinNavigationController.instance;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            navigatorKey: navKey,
            navigatorObservers: [controller.routeObserver],
            home: const Scaffold(body: Text('Origin Feed')),
          ),
        ),
      );

      final ctx = navKey.currentContext!;
      controller.openPin(ctx, _makePin('1'), enableHero: false);
      await tester.pumpAndSettle();
      // Depth 1 shows back arrow
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);

      controller.openPin(ctx, _makePin('2'), enableHero: false);
      await tester.pumpAndSettle();
      // Depth >= 2 morphs into return-to-feed grid icon
      expect(find.byIcon(Icons.grid_view_rounded), findsOneWidget);

      controller.openPin(ctx, _makePin('3'), enableHero: false);
      await tester.pumpAndSettle();
      expect(controller.currentSessionDepth, 3);

      // Tap return-to-feed icon -> jumps directly back to Origin Feed
      await tester.tap(find.byIcon(Icons.grid_view_rounded));
      await tester.pumpAndSettle();

      expect(controller.currentSessionPinIds, isEmpty);
      expect(find.text('Origin Feed'), findsOneWidget);
    });

    test('backToFeed string localized in EN, RU, and ZH', () {
      AppStrings.setLanguage(AppLanguage.en);
      expect(AppStrings.backToFeed, 'Back to feed');
      AppStrings.setLanguage(AppLanguage.ru);
      expect(AppStrings.backToFeed, 'К ленте');
      AppStrings.setLanguage(AppLanguage.zh);
      expect(AppStrings.backToFeed, '返回主页');
      AppStrings.setLanguage(AppLanguage.en);
    });
  });
}
