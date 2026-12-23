import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinberry/core/app_dimensions.dart';
import 'package:pinberry/core/app_strings.dart';
import 'package:pinberry/core/image_memory_cache.dart';
import 'package:pinberry/core/oklab_color.dart';
import 'package:pinberry/core/pocketbase_client.dart';
import 'package:pinberry/models/pin_model.dart';
import 'package:pinberry/models/user_model.dart';
import 'package:pinberry/providers/albums_provider.dart';
import 'package:pinberry/providers/auth_provider.dart';
import 'package:pinberry/providers/likes_provider.dart';
import 'package:pinberry/providers/theme_provider.dart';
import 'package:pinberry/screens/favourites_screen.dart';
import 'package:pinberry/screens/pin_detail_screen.dart';
import 'package:pinberry/services/pin_navigation_controller.dart';
import 'package:pinberry/widgets/pattern_background.dart';
import 'package:pinberry/widgets/pin_card.dart';
import 'package:pinberry/widgets/pin_image.dart';
import 'package:pinberry/widgets/save_to_album_sheet.dart';
import 'package:pinberry/widgets/ui/app_dialog.dart';
import 'package:pinberry/widgets/ui/glass_surface.dart';
import 'package:pocketbase/pocketbase.dart';

PinModel _makePin(int i, {String userId = 'u1'}) => PinModel(
      id: 'pin_$i',
      title: 'Pin $i',
      description: '',
      photo: '',
      userId: userId,
      aspectRatio: 0.75 + (i % 4) * 0.15,
      created: DateTime(2026, 1, 1),
      updated: DateTime(2026, 1, 1),
    );

class _FakeLikesNotifier extends LikesNotifier {
  _FakeLikesNotifier() : super(PocketBase('http://127.0.0.1:8090'));

  void setLikes(Map<String, String> likes) {
    state = state.copyWith(userLikes: likes);
  }

  void setLoadingLiked({required bool isLoading, bool hasLoaded = false, List<PinModel>? likedPins}) {
    state = state.copyWith(
      isLoadingLikedPins: isLoading,
      hasLoadedLikedPins: hasLoaded,
      likedPins: likedPins,
    );
  }

  @override
  Future<void> loadUserLikes({bool forceRefresh = false}) async {
    // No-op in deterministic widget tests
  }
}

class _FakeAlbumsNotifier extends AlbumsNotifier {
  _FakeAlbumsNotifier() : super(PocketBase('http://127.0.0.1:8090'));

  void setLoading(bool isLoading) {
    state = state.copyWith(isLoading: isLoading);
  }

  @override
  Future<void> fetchUserAlbums() async {}

  @override
  Future<void> fetchAllAlbums({bool showHidden = false}) async {}
}

class _OwnerAuthNotifier extends AuthNotifier {
  _OwnerAuthNotifier(String userId) : super(PocketBase('http://127.0.0.1:8090')) {
    state = AuthState(
      status: AuthStatus.authenticated,
      user: UserModel(
        id: userId,
        email: 'owner@pinberry.test',
        username: 'owner',
        name: 'Owner',
      ),
    );
  }
}

double? _extractBlurSigma(BackdropFilter bf) {
  final desc = bf.filter.toString();
  final match = RegExp(r'ImageFilter\.blur\(([\d.]+),').firstMatch(desc);
  if (match == null) return null;
  return double.tryParse(match.group(1)!);
}

void main() {
  setUpAll(() {
    PocketBaseService.initializeForTesting(PocketBase('http://127.0.0.1:8090'));
  });

  setUp(() {
    PinNavigationController.instance.resetForTesting();
  });

  group('Performance Benchmarks & Caching Invariants', () {
    test('OklabGradient.linear and ThemeState getters return cached identical instances', () {
      const state = ThemeState(isGradientEnabled: true);
      final first = state.activeGradient;
      final firstPattern = state.patternGradient;
      final instances = <int>{};

      final sw = Stopwatch()..start();
      for (var i = 0; i < 500; i++) {
        final g = state.activeGradient;
        instances.add(identityHashCode(g));
        expect(identical(g, first), isTrue);
        expect(identical(state.patternGradient, firstPattern), isTrue);
      }
      sw.stop();

      // ignore: avoid_print
      print('[AFTER] ThemeState.activeGradient 500 reads: ${instances.length} unique instance(s) in ${sw.elapsedMicroseconds} us');
      expect(instances.length, 1);

      final g1 = OklabGradient.linear(colors: const [Color(0xFFE60023), Color(0xFFFF4D6D)]);
      final g2 = OklabGradient.linear(colors: const [Color(0xFFE60023), Color(0xFFFF4D6D)]);
      expect(identical(g1, g2), isTrue);
      expect(identical(state.darkTheme, state.darkTheme), isTrue);
      expect(identical(state.lightTheme, state.lightTheme), isTrue);
    });

    testWidgets('PatternBackground isolates static pattern inside a RepaintBoundary', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: PatternBackground(
                child: Text('Feed'),
              ),
            ),
          ),
        ),
      );

      final shaderMask = find.byType(ShaderMask);
      expect(shaderMask, findsOneWidget);
      final boundaryAncestor = find.ancestor(
        of: shaderMask,
        matching: find.byType(RepaintBoundary),
      );
      expect(boundaryAncestor, findsWidgets);
    });

    testWidgets('PinCard only rebuilds the toggled pin when likesProvider changes', (tester) async {
      final likesNotifier = _FakeLikesNotifier();
      final pins = List.generate(4, _makePin);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            likesProvider.overrideWith((_) => likesNotifier),
          ],
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(
              body: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2),
                itemCount: pins.length,
                itemBuilder: (_, i) => PinCard(pin: pins[i], enableHero: false),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Initially zero favorite badges
      expect(find.byIcon(Icons.favorite_rounded), findsNothing);

      // Toggle like on pin_0 — only pin_0 gets a favorite badge and rebuilds
      final rebuiltIds = <String>[];
      final origOnRebuild = debugOnRebuildDirtyWidget;
      debugOnRebuildDirtyWidget = (Element e, bool builtOnce) {
        final w = e.widget;
        if (w is PinCard) {
          rebuiltIds.add(w.pin.id);
        }
        origOnRebuild?.call(e, builtOnce);
      };

      try {
        likesNotifier.setLikes({'pin_0': 'like_0'});
        await tester.pump();
      } finally {
        debugOnRebuildDirtyWidget = origOnRebuild;
      }

      expect(rebuiltIds, equals(['pin_0']));
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    });

    testWidgets('60-frame scroll benchmark with PatternBackground + GlassAppBar + 40 PinCards', (tester) async {
      final controller = ScrollController();
      final pins = List.generate(40, _makePin);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: BackdropGroup(
              child: Scaffold(
                extendBodyBehindAppBar: true,
                appBar: const GlassAppBar(
                  useBackdropGroup: true,
                  title: Text('Feed'),
                ),
                body: PatternBackground(
                  child: CustomScrollView(
                    controller: controller,
                    slivers: [
                      const SliverToBoxAdapter(child: SizedBox(height: 80)),
                      SliverMasonryGrid.count(
                        crossAxisCount: 2,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childCount: pins.length,
                        itemBuilder: (_, i) => PinCard(pin: pins[i], enableHero: false),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final frameTimesUs = <int>[];
      final sw = Stopwatch();
      for (var frame = 1; frame <= 60; frame++) {
        sw
          ..reset()
          ..start();
        controller.jumpTo(frame * 12.0);
        await tester.pump(const Duration(milliseconds: 16));
        sw.stop();
        frameTimesUs.add(sw.elapsedMicroseconds);
      }
      frameTimesUs.sort();
      final meanUs = frameTimesUs.reduce((a, b) => a + b) / frameTimesUs.length;
      final p95Us = frameTimesUs[(frameTimesUs.length * 0.95).floor() - 1];
      // ignore: avoid_print
      print('[AFTER] 60-frame scroll: mean=${meanUs.toStringAsFixed(0)} us, p95=$p95Us us, max=${frameTimesUs.last} us');
      controller.dispose();
    });

    testWidgets('PinDetailScreen (owner) uses at most 2 BackdropFilters inside BackdropGroup', (tester) async {
      final pin = _makePin(0, userId: 'owner_1');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith((_) => _OwnerAuthNotifier('owner_1')),
          ],
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: PinDetailScreen(pin: pin, enableHero: false),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 450));

      final count = find.byType(BackdropFilter).evaluate().length;
      // ignore: avoid_print
      print('[AFTER] PinDetailScreen BackdropFilter count (owner): $count');
      expect(count, lessThanOrEqualTo(2));
      expect(find.byType(BackdropGroup), findsOneWidget);
      expect(find.byType(GlassActionPill), findsOneWidget);
    });
  });

  group('Blur-Safe Transition Invariants', () {
    testWidgets('AppDialog animates blur sigma 0 -> 14 with no Opacity/FadeTransition ancestor', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => AppDialog.show(
                    context,
                    builder: (_) => const AppDialog(
                      title: 'Test',
                      content: Text('Body'),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump(); // t = 0
      expect(find.byType(BackdropFilter), findsNothing);

      // Mid-transition
      await tester.pump(const Duration(milliseconds: 50));
      final midFinder = find.byType(BackdropFilter);
      expect(midFinder, findsOneWidget);
      expect(
        find.ancestor(of: midFinder, matching: find.byType(FadeTransition)),
        findsNothing,
      );
      expect(
        find.ancestor(of: midFinder, matching: find.byType(Opacity)),
        findsNothing,
      );
      final midSigma = _extractBlurSigma(tester.widget<BackdropFilter>(midFinder));
      // ignore: avoid_print
      print('[AFTER] AppDialog mid-transition: hasFadeAncestor=false, hasOpacityAncestor=false, sigma=$midSigma');
      expect(midSigma, isNotNull);
      expect(midSigma!, greaterThan(0.0));
      expect(midSigma, lessThan(14.0));

      // Settled
      await tester.pumpAndSettle();
      final endSigma = _extractBlurSigma(tester.widget<BackdropFilter>(find.byType(BackdropFilter)));
      expect(endSigma, closeTo(14.0, 0.01));
    });

    testWidgets('AnimatedGlassSurface ramps blur sigma without Opacity ancestor', (tester) async {
      Widget buildHarness(bool visible) => ProviderScope(
            child: MaterialApp(
              theme: ThemeData.dark(),
              home: Scaffold(
                body: AnimatedGlassSurface(
                  visible: visible,
                  duration: const Duration(milliseconds: 200),
                  blurSigma: 12.0,
                  child: const Text('Glass'),
                ),
              ),
            ),
          );

      await tester.pumpWidget(buildHarness(false));
      expect(find.byType(BackdropFilter), findsNothing);

      await tester.pumpWidget(buildHarness(true));
      await tester.pump(const Duration(milliseconds: 50));
      final midFinder = find.byType(BackdropFilter);
      expect(midFinder, findsOneWidget);
      expect(
        find.ancestor(of: midFinder, matching: find.byType(Opacity)),
        findsNothing,
      );
      final midSigma = _extractBlurSigma(tester.widget<BackdropFilter>(midFinder));
      expect(midSigma, isNotNull);
      expect(midSigma!, greaterThan(0.0));
      expect(midSigma, lessThan(12.0));

      await tester.pumpAndSettle();
      final endSigma = _extractBlurSigma(tester.widget<BackdropFilter>(find.byType(BackdropFilter)));
      expect(endSigma, closeTo(12.0, 0.01));
    });

    testWidgets('SmartPinPageRoute does not wrap PinDetailScreen glass controls in FadeTransition/Opacity', (tester) async {
      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            navigatorKey: navKey,
            navigatorObservers: [PinNavigationController.instance.routeObserver],
            theme: ThemeData.dark(),
            home: const Scaffold(body: Text('Origin Feed')),
          ),
        ),
      );

      PinNavigationController.instance.openPin(
        navKey.currentContext!,
        _makePin(42),
        enableHero: false,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      final glassControls = find.byType(GlassIconButton);
      expect(glassControls, findsOneWidget);
      expect(
        find.ancestor(of: glassControls, matching: find.byType(FadeTransition)),
        findsNothing,
      );
      expect(
        find.ancestor(of: glassControls, matching: find.byType(Opacity)),
        findsNothing,
      );

      final pill = find.byType(GlassActionPill);
      expect(pill, findsOneWidget);
      expect(
        find.ancestor(of: pill, matching: find.byType(FadeTransition)),
        findsNothing,
      );
      expect(
        find.ancestor(of: pill, matching: find.byType(Opacity)),
        findsNothing,
      );

      // Pump past 380ms zoom-hint timer so no pending timer remains
      await tester.pump(const Duration(milliseconds: 500));
    });
  });

  group('Pin Radius, Concentric Nesting, Hero Shuttle & Loading State Tests', () {
    test('AppDimensions pinRadius is 10px, cardRadius stays 16px, and nestedRadius follows Outer - Padding', () {
      expect(AppDimensions.pinRadius, 10.0);
      expect(AppDimensions.pinBorderRadius.topLeft.x, 10.0);
      expect(AppDimensions.cardRadius, 16.0);
      expect(AppDimensions.nestedRadius(24, 8), 16.0);
      expect(AppDimensions.nestedRadius(16, 4), 12.0);
      expect(AppDimensions.nestedRadius(10, 8), 6.0); // clamped to min 6
    });

    test('ImageMemoryCache.getImageProvider caches and returns identical MemoryImage', () {
      final key = 'http://127.0.0.1:8090/test/provider_cache.jpg';
      ImageMemoryCache.instance.put(key, Uint8List.fromList([1, 2, 3, 4]));
      final p1 = ImageMemoryCache.instance.getImageProvider(key);
      final p2 = ImageMemoryCache.instance.getImageProvider(key);
      expect(p1, isNotNull);
      expect(identical(p1, p2), isTrue);
      ImageMemoryCache.instance.remove(key);
      expect(ImageMemoryCache.instance.getImageProvider(key), isNull);
    });

    testWidgets('buildPinHeroShuttle morphs 10px -> 16px without mounting PinImage', (tester) async {
      // Valid 1x1 transparent PNG bytes so Image codec decodes cleanly
      final validPng = Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
        0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
        0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
        0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
      ]);
      final pin = _makePin(99).copyWith(photo: 'hero_test.jpg');
      ImageMemoryCache.instance.put(pin.thumbnailUrl, validPng);
      final anim = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 300),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: buildPinHeroShuttle(
                pin: pin,
                animation: anim,
                toHeroContext: context,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(PinImage), findsNothing);
      final r0 = tester.widget<ClipRRect>(find.byType(ClipRRect)).borderRadius as BorderRadius;
      expect(r0.topLeft.x, closeTo(10.0, 0.01));

      anim.value = 1.0;
      await tester.pump();
      final r1 = tester.widget<ClipRRect>(find.byType(ClipRRect)).borderRadius as BorderRadius;
      expect(r1.topLeft.x, closeTo(16.0, 0.01));

      anim.dispose();
      ImageMemoryCache.instance.remove(pin.thumbnailUrl);
    });

    testWidgets('FavouritesScreen shows CircularProgressIndicator while loading and renders likedPins independently', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final likesNotifier = _FakeLikesNotifier();
      final albumsNotifier = _FakeAlbumsNotifier();
      likesNotifier.setLoadingLiked(isLoading: true, hasLoaded: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            likesProvider.overrideWith((_) => likesNotifier),
            albumsProvider.overrideWith((_) => albumsNotifier),
          ],
          child: const MaterialApp(
            home: FavouritesScreen(),
          ),
        ),
      );
      await tester.pump();

      // Shows loading spinner instead of flashing empty state or partial feed
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(AppStrings.noLikedPinsYet), findsNothing);

      // Populate full likedPins independently of pinsProvider.pins
      final liked = [_makePin(101), _makePin(102), _makePin(103)];
      likesNotifier.setLoadingLiked(isLoading: false, hasLoaded: true, likedPins: liked);
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(PinCard), findsNWidgets(3));
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('SaveToAlbumSheet shows CircularProgressIndicator while albums load', (tester) async {
      final albumsNotifier = _FakeAlbumsNotifier();
      albumsNotifier.setLoading(true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            albumsProvider.overrideWith((_) => albumsNotifier),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SaveToAlbumSheet(pin: _makePin(1)),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(AppStrings.noCollectionsYet), findsNothing);
    });
  });
}
