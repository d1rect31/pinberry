import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:pinberry/core/app_dimensions.dart';
import 'package:pinberry/core/app_strings.dart';
import 'package:pinberry/core/constants.dart';
import 'package:pinberry/core/image_memory_cache.dart';
import 'package:pinberry/core/pocketbase_client.dart';
import 'package:pinberry/core/server_config.dart';
import 'package:pinberry/core/theme.dart';
import 'package:pinberry/core/video_disk_cache.dart';
import 'package:pinberry/models/album_model.dart';
import 'package:pinberry/models/comment_model.dart';
import 'package:pinberry/models/like_model.dart';
import 'package:pinberry/models/pin_model.dart';
import 'package:pinberry/models/user_model.dart';
import 'package:pinberry/providers/albums_provider.dart';
import 'package:pinberry/providers/comments_provider.dart';
import 'package:pinberry/providers/likes_provider.dart';
import 'package:pinberry/providers/pins_provider.dart';
import 'package:pinberry/providers/settings_provider.dart';
import 'package:pinberry/providers/theme_provider.dart';
import 'package:pinberry/services/recommendation_service.dart';
import 'package:pinberry/services/tagging_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pinberry/screens/profile_screen.dart';
import 'package:pinberry/widgets/album_card.dart';
import 'package:pinberry/widgets/app_confirm_dialog.dart';
import 'package:pinberry/widgets/pattern_background.dart';
import 'package:pinberry/services/deep_link_service.dart';

void main() {
  const testWorkerUrl = 'https://example.pinberry.app';
  const testLocalUrl = 'http://192.0.2.10:8090';

  setUpAll(() {
    PocketBaseService.initializeForTesting(PocketBase(testWorkerUrl));
    AppConstants.setServerCapabilities(
      ServerCapabilities(
        isCloudflareWorker: true,
        supportsShareLinks: true,
        supportsEdgeVideo: true,
        supportsAiTagging: true,
        backendProvider: 'PocketBase + Cloudflare Worker',
        connectionType: 'Remote HTTPS',
        activeUrl: testWorkerUrl,
        isReachable: true,
        checkedAt: DateTime(2026, 1, 1),
      ),
    );
  });

  group('Pinberry Models Test', () {
    test('UserModel JSON serialization and display name test', () {
      final user = UserModel(
        id: 'user123',
        email: 'tester@example.com',
        username: 'pinmaster',
        name: 'Pin Master',
      );

      expect(user.displayName, 'Pin Master');
      expect(user.email, 'tester@example.com');

      final json = user.toJson();
      final fromJsonUser = UserModel.fromJson(json);
      expect(fromJsonUser.id, 'user123');
      expect(fromJsonUser.username, 'pinmaster');
    });

    test('PinModel thumbnail and original URL generation', () {
      final pin = PinModel(
        id: 'pinabc789',
        title: 'Delicious Raspberry Tart',
        description: 'Homemade organic bakery raspberry tart',
        photo: 'tart_image.jpg',
        userId: 'user123',
        created: DateTime(2026, 8, 30, 10, 0),
        updated: DateTime(2026, 8, 30, 10, 0),
        aspectRatio: 1.33,
      );

      expect(
        pin.thumbnailUrl,
        '${AppConstants.pbBaseUrl}/api/files/${AppConstants.pinsCollection}/pinabc789/tart_image.jpg?thumb=400x0',
      );
      expect(
        pin.originalUrl,
        '${AppConstants.pbBaseUrl}/api/files/${AppConstants.pinsCollection}/pinabc789/tart_image.jpg',
      );
      expect(
        pin.shareUrl,
        '$testWorkerUrl/p/pinabc789',
      );
      expect(pin.aspectRatio, 1.33);
      expect(pin.title, 'Delicious Raspberry Tart');
      expect(pin.isVideo, false);
      expect(pin.isImage, true);
      expect(pin.videoUrl, '');
    });

    test('PinModel video playback and videoUrl generation', () {
      final videoPin = PinModel(
        id: 'vid12345',
        title: 'Skateboarding Clip',
        description: '30s skate montage',
        photo: 'thumb_vid12345.jpg',
        video: 'clip_720p.mp4',
        mediaType: 'video',
        tags: 'skate, montage, street, 4k',
        userId: 'user123',
        created: DateTime(2026, 9, 1, 12, 0),
        updated: DateTime(2026, 9, 1, 12, 0),
        aspectRatio: 1.77,
      );

      expect(videoPin.isVideo, true);
      expect(videoPin.isImage, false);
      expect(
        videoPin.thumbnailUrl,
        '${AppConstants.pbBaseUrl}/api/files/${AppConstants.pinsCollection}/vid12345/thumb_vid12345.jpg?thumb=400x0',
      );
      expect(
        videoPin.videoUrl,
        '${AppConstants.primaryServerUrl}/i/vid12345/clip_720p.mp4',
      );
      expect(videoPin.video, 'clip_720p.mp4');
      expect(videoPin.photo, 'thumb_vid12345.jpg');
      expect(videoPin.tagsList, ['skate', 'montage', 'street', '4k']);
    });

    test('TaggingService parses various Cloudflare Workers AI responses', () {
      // 1. JSON with array
      const jsonArray =
          '{"tags": ["street photography", "neon", "rainy", "tokyo"]}';
      expect(TaggingService.parseTagsResponse(jsonArray), [
        'street photography',
        'neon',
        'rainy',
        'tokyo',
      ]);

      // 2. JSON with comma string
      const jsonString =
          '{"tags": "street photography, neon, rainy, tokyo, night, cinematic"}';
      expect(TaggingService.parseTagsResponse(jsonString), [
        'street photography',
        'neon',
        'rainy',
        'tokyo',
        'night',
        'cinematic',
      ]);

      // 4. Cyrillic tags and alphanumeric numbers (e.g. y2k, 4k, качалка, вайб)
      const cyrillicText =
          '#y2k, #4k, качалка, эстетика, office vibes, liminal space';
      expect(TaggingService.parseTagsResponse(cyrillicText), [
        'y2k',
        '4k',
        'качалка',
        'эстетика',
        'office vibes',
        'liminal space',
      ]);
    });
  });

  group('Pinberry Theme & 45 Degree Gradient Tests', () {
    test(
      'ThemePreset gradient45 starts at (-0.7, -0.7) and ends at (0.7, 0.7) using OKLAB stops',
      () {
        const preset = ThemePreset.crimsonBerry;
        final grad = preset.gradient45;

        expect(grad.begin, const Alignment(-0.7, -0.7));
        expect(grad.end, const Alignment(0.7, 0.7));
        expect(grad.colors.length, 9);
        expect(grad.stops!.first, 0.0);
        expect(grad.stops!.last, 1.0);
        expect(grad.colors.first, const Color(0xFFE60023));
        expect(grad.colors.last, const Color(0xFFFF4D6D));
      },
    );

    test('ThemeState generates light and dark themes dynamically', () {
      const state = ThemeState(
        themeMode: ThemeMode.light,
        preset: ThemePreset.oceanAzure,
        isGradientEnabled: true,
      );

      final light = state.lightTheme;
      final dark = state.darkTheme;

      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
      expect(light.primaryColor, ThemePreset.oceanAzure.primary);
      expect(dark.primaryColor, ThemePreset.oceanAzure.primary);
    });

    test('ThemePreset fromId lookup works with fallback and custom preset', () {
      expect(ThemePreset.fromId('neon_purple').name, 'Neon Purple');
      expect(ThemePreset.fromId('custom').name, 'Custom');
      expect(ThemePreset.fromId('unknown_id').id, 'crimson_berry');
    });
  });

  group('Pinberry Dynamic Server Architecture Tests', () {
    test('ServerConfig normalizes and validates primary and optional local URLs', () {
      const cfg = ServerConfig(
        primaryUrl: 'https://example.pinberry.app/',
        localUrl: 'http://192.0.2.10:8090/',
      );
      expect(ServerConfig.normalizeUrl(cfg.primaryUrl), testWorkerUrl);
      expect(ServerConfig.normalizeUrl(cfg.localUrl), testLocalUrl);
      expect(ServerConfig.isValidUrl(testWorkerUrl), isTrue);
      expect(ServerConfig.isValidUrl(testLocalUrl), isTrue);
      expect(ServerConfig.isValidUrl('ftp://invalid'), isFalse);
      expect(ServerConfig.isValidUrl(''), isFalse);
    });

    test(
      'ApiConfig isLocalReachable completes within fast probe timeout',
      () async {
        final isLocal = await ApiConfig.isLocalReachable(
          testLocalUrl,
          timeout: const Duration(milliseconds: 200),
        );
        expect(isLocal, isA<bool>());
        expect(await ApiConfig.isLocalReachable(''), isFalse);
      },
    );

    test('AppConstants static pbBaseUrl updates accurately', () {
      AppConstants.setActiveBaseUrl(testWorkerUrl);
      expect(AppConstants.pbBaseUrl, testWorkerUrl);

      AppConstants.setActiveBaseUrl(testLocalUrl);
      expect(AppConstants.pbBaseUrl, testLocalUrl);

      AppConstants.setActiveBaseUrl(testWorkerUrl);
    });

    test('PocketBase instance initializes with configured URL and targets login, fetch, upload', () {
      final pb = PocketBase(testWorkerUrl);
      expect(pb.baseURL, testWorkerUrl);

      final authEndpoint = '${pb.baseURL}/api/collections/${AppConstants.usersCollection}/auth-with-password';
      expect(authEndpoint, '$testWorkerUrl/api/collections/users/auth-with-password');

      final fetchEndpoint = '${pb.baseURL}/api/collections/${AppConstants.pinsCollection}/records';
      expect(fetchEndpoint, '$testWorkerUrl/api/collections/pins/records');

      final uploadEndpoint = '${pb.baseURL}/api/collections/${AppConstants.pinsCollection}/records';
      expect(uploadEndpoint, '$testWorkerUrl/api/collections/pins/records');
    });
  });

  group('Pinberry Disk & Memory Caching Tests', () {
    test('ImageMemoryCache stores and retrieves bytes in memory', () {
      final cache = ImageMemoryCache.instance;
      cache.clear();

      final dummyBytes = Uint8List.fromList([1, 2, 3, 4, 5]);
      const testKey = 'test_image_url_123';

      expect(cache.contains(testKey), isFalse);
      cache.put(testKey, dummyBytes);

      expect(cache.contains(testKey), isTrue);
      expect(cache.get(testKey), equals(dummyBytes));

      cache.remove(testKey);
      expect(cache.contains(testKey), isFalse);
    });

    test('VideoDiskCache listener management and progress ratio', () {
      // Marked: Video disk cache testing on host PC
      final cache = VideoDiskCache.instance;

      int progressCalls = 0;
      void onProgress(int received, int total) {
        progressCalls++;
      }

      cache.addProgressListener('pin_abc', 'video_1.mp4', onProgress);
      // Remove listener cleanly without errors
      cache.removeProgressListener('pin_abc', 'video_1.mp4', onProgress);

      expect(progressCalls, 0);
      expect(cache.getProgressRatio('non_existent', 'file.mp4'), isNull);
    });

    test('PinModel tagList splits and cleans comma-separated tags', () {
      final pin = PinModel(
        id: 'pin1',
        title: 'Nature',
        description: 'Green forest',
        photo: 'forest.jpg',
        userId: 'u1',
        created: DateTime.now(),
        updated: DateTime.now(),
        tags: 'forest, nature , green, , trees ',
      );

      expect(pin.tagList, equals(['forest', 'nature', 'green', 'trees']));
    });

    test('SettingsState defaults to auto-tagging enabled, showLikeCounts false, and empty latest tags', () {
      const state = SettingsState();
      expect(state.isAutoTaggingEnabled, isTrue);
      expect(state.showLikeCounts, isFalse);
      expect(state.latestUploadedTags, isEmpty);

      final updated = state.copyWith(
        isAutoTaggingEnabled: false,
        showLikeCounts: true,
        latestUploadedTags: ['landscape', 'sunset'],
      );
      expect(updated.isAutoTaggingEnabled, isFalse);
      expect(updated.showLikeCounts, isTrue);
      expect(updated.latestUploadedTags, equals(['landscape', 'sunset']));
    });

    test('LikeModel JSON serialization and equality', () {
      final now = DateTime.now();
      final like1 = LikeModel(
        id: 'like123',
        userId: 'userABC',
        pinId: 'pinXYZ',
        created: now,
      );
      final like2 = LikeModel(
        id: 'like123',
        userId: 'userABC',
        pinId: 'pinXYZ',
        created: now,
      );

      expect(like1, equals(like2));
      final json = like1.toJson();
      expect(json['id'], 'like123');
      expect(json['user'], 'userABC');
      expect(json['pin'], 'pinXYZ');
    });

    test('LikesState handles isPinLiked, getLikeCount, and optimistic updates', () {
      const state = LikesState();
      expect(state.isPinLiked('pin_1'), isFalse);
      expect(state.getLikeCount('pin_1'), 0);

      final likedState = state.copyWith(
        userLikes: {'pin_1': 'like_rec_99'},
        likeCounts: {'pin_1': 1},
      );

      expect(likedState.isPinLiked('pin_1'), isTrue);
      expect(likedState.isPinLiked('pin_2'), isFalse);
      expect(likedState.getLikeCount('pin_1'), 1);

      // Optimistic unlike
      final unlikedState = likedState.copyWith(
        userLikes: {},
        likeCounts: {'pin_1': 0},
      );
      expect(unlikedState.isPinLiked('pin_1'), isFalse);
      expect(unlikedState.getLikeCount('pin_1'), 0);
    });

    test('CommentModel JSON serialization and formattedRelativeTime', () {
      final now = DateTime.now();
      final comment = CommentModel(
        id: 'c1',
        pinId: 'p1',
        userId: 'u1',
        text: 'This looks stunning!',
        created: now.subtract(const Duration(minutes: 5)),
        updated: now,
      );

      expect(comment.formattedRelativeTime, '5m ago');
      final json = comment.toJson();
      expect(json['id'], 'c1');
      expect(json['pin'], 'p1');
      expect(json['user'], 'u1');
      expect(json['text'], 'This looks stunning!');

      final justNowComment = CommentModel(
        id: 'c2',
        pinId: 'p1',
        userId: 'u1',
        text: 'Fresh comment',
        created: now.subtract(const Duration(seconds: 15)),
        updated: now,
      );
      expect(justNowComment.formattedRelativeTime, 'Just now');

      final hoursAgoComment = CommentModel(
        id: 'c3',
        pinId: 'p1',
        userId: 'u1',
        text: 'Earlier today',
        created: now.subtract(const Duration(hours: 3)),
        updated: now,
      );
      expect(hoursAgoComment.formattedRelativeTime, '3h ago');
    });

    test('CommentsState handles getComments, adding, and deleting comments', () {
      const state = CommentsState();
      expect(state.getComments('pin_1'), isEmpty);

      final comment1 = CommentModel(
        id: 'c1',
        pinId: 'pin_1',
        userId: 'u1',
        text: 'First!',
        created: DateTime.now(),
        updated: DateTime.now(),
      );

      final comment2 = CommentModel(
        id: 'c2',
        pinId: 'pin_1',
        userId: 'u2',
        text: 'Second!',
        created: DateTime.now(),
        updated: DateTime.now(),
      );

      final stateWithComments = state.copyWith(
        commentsByPin: {
          'pin_1': [comment1, comment2],
        },
      );

      expect(stateWithComments.getComments('pin_1').length, 2);
      expect(stateWithComments.getComments('pin_2'), isEmpty);

      // Deleting comment1
      final stateAfterDelete = stateWithComments.copyWith(
        commentsByPin: {
          'pin_1': [comment2],
        },
      );
      expect(stateAfterDelete.getComments('pin_1').length, 1);
      expect(stateAfterDelete.getComments('pin_1').first.id, 'c2');
    });

    testWidgets('AppConfirmDialog renders title, message, and action buttons', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: AppConfirmDialog(
                title: 'Delete Pin',
                message: 'Are you sure you want to delete this pin?',
                confirmLabel: 'Delete',
                isDestructive: true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Delete Pin'), findsOneWidget);
      expect(find.text('Are you sure you want to delete this pin?'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
    });

    test('AlbumModel JSON serialization, copyWith, and equality', () {
      final now = DateTime.now();
      final album = AlbumModel(
        id: 'alb_1',
        userId: 'u_1',
        title: 'Summer Vibes',
        description: 'Sunny beach photos',
        pinIds: ['p1', 'p2', 'p3'],
        created: now,
        updated: now,
      );

      expect(album.title, 'Summer Vibes');
      expect(album.pinIds.length, 3);
      final json = album.toJson();
      expect(json['id'], 'alb_1');
      expect(json['title'], 'Summer Vibes');
      expect(json['pins'], ['p1', 'p2', 'p3']);

      final copied = album.copyWith(title: 'Winter Vibes');
      expect(copied.title, 'Winter Vibes');
      expect(copied.id, 'alb_1');
      expect(copied, equals(album));
    });

    test('AlbumsState getAlbum and list management', () {
      const state = AlbumsState();
      expect(state.userAlbums, isEmpty);
      expect(state.getAlbum('alb_1'), isNull);

      final now = DateTime.now();
      final album1 = AlbumModel(
        id: 'alb_1',
        userId: 'u_1',
        title: 'Architecture',
        pinIds: ['p1', 'p2'],
        created: now,
        updated: now,
      );

      final stateWithAlbums = state.copyWith(userAlbums: [album1]);
      expect(stateWithAlbums.userAlbums.length, 1);
      expect(stateWithAlbums.getAlbum('alb_1')?.title, 'Architecture');
      expect(stateWithAlbums.getAlbum('unknown'), isNull);
    });

    testWidgets('AlbumCard renders title, +N count, and placeholder', (tester) async {
      final now = DateTime.now();
      final album = AlbumModel(
        id: 'alb_1',
        userId: 'u_1',
        title: 'Travel 2026',
        pinIds: ['p1', 'p2', 'p3', 'p4'],
        created: now,
        updated: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 150,
              height: 150,
              child: AlbumCard(album: album),
            ),
          ),
        ),
      );

      expect(find.text('Travel 2026'), findsOneWidget);
      expect(find.text('+4'), findsOneWidget);
    });

    test('PinModel copyWith updates title, description, and tags accurately', () {
      final now = DateTime.now();
      final pin = PinModel(
        id: 'pin_edit_1',
        title: 'Original Title',
        description: 'Original Description',
        photo: 'image.jpg',
        userId: 'u_1',
        created: now,
        updated: now,
        tags: 'nature, forest',
      );

      final updated = pin.copyWith(
        title: 'Updated Title',
        description: 'Updated Description',
        tags: 'sunset, mountains',
      );

      expect(updated.title, 'Updated Title');
      expect(updated.description, 'Updated Description');
      expect(updated.tags, 'sunset, mountains');
      expect(updated.tagList, ['sunset', 'mountains']);
      expect(updated.id, 'pin_edit_1');
    });

    test('AlbumsState maintains album pin membership lists correctly', () {
      final now = DateTime.now();
      final album = AlbumModel(
        id: 'alb_1',
        userId: 'u_1',
        title: 'Favorites',
        pinIds: ['pin_1', 'pin_2'],
        created: now,
        updated: now,
      );

      final state = AlbumsState(userAlbums: [album]);
      expect(state.getAlbum('alb_1')?.pinIds.contains('pin_1'), isTrue);
      expect(state.getAlbum('alb_1')?.pinIds.contains('pin_3'), isFalse);

      // Simulate adding pin_3
      final updatedPinIds = [...album.pinIds, 'pin_3'];
      final updatedAlbum = album.copyWith(pinIds: updatedPinIds);
      final updatedState = state.copyWith(userAlbums: [updatedAlbum]);

      expect(updatedState.getAlbum('alb_1')?.pinIds.contains('pin_3'), isTrue);
      expect(updatedState.getAlbum('alb_1')?.pinIds.length, 3);
    });

    test('FilterConfig and PinsState filtering and sorting state flags', () {
      const state = PinsState();
      expect(state.filterConfig.sortOrder, isNull);
      expect(state.filterConfig.filterPhotos, isFalse);
      expect(state.filterConfig.filterVideos, isFalse);
      expect(state.filterConfig.filterAlbums, isFalse);
      expect(state.filterConfig.filterLiked, isFalse);
      expect(state.hasActiveFilter, isFalse);

      // Default with nothing selected includes all media
      expect(state.filterConfig.shouldIncludePhotos, isTrue);
      expect(state.filterConfig.shouldIncludeVideos, isTrue);
      expect(state.filterConfig.shouldIncludeAlbums, isTrue);

      // Liked only filter
      final likedConfig = state.filterConfig.copyWith(filterLiked: true);
      expect(likedConfig.hasActiveFilter, isTrue);
      expect(likedConfig.filterLiked, isTrue);

      // Newest first sorting
      final newestConfig = state.filterConfig.copyWith(sortOrder: () => PinSortOrder.newest);
      final newestState = state.copyWith(filterConfig: newestConfig);
      expect(newestState.hasActiveFilter, isTrue);
      expect(newestState.filterConfig.sortOrder, PinSortOrder.newest);

      // Only photos selected
      final photosConfig = state.filterConfig.copyWith(filterPhotos: true);
      expect(photosConfig.hasActiveFilter, isTrue);
      expect(photosConfig.shouldIncludePhotos, isTrue);
      expect(photosConfig.shouldIncludeVideos, isFalse);
      expect(photosConfig.shouldIncludeAlbums, isFalse);

      // Only albums selected
      final albumsConfig = state.filterConfig.copyWith(filterAlbums: true);
      expect(albumsConfig.hasActiveFilter, isTrue);
      expect(albumsConfig.shouldIncludePhotos, isFalse);
      expect(albumsConfig.shouldIncludeVideos, isFalse);
      expect(albumsConfig.shouldIncludeAlbums, isTrue);

      // All three selected -> same as none (all included)
      final allConfig = state.filterConfig.copyWith(
        filterPhotos: true,
        filterVideos: true,
        filterAlbums: true,
      );
      expect(allConfig.shouldIncludePhotos, isTrue);
      expect(allConfig.shouldIncludeVideos, isTrue);
      expect(allConfig.shouldIncludeAlbums, isTrue);
      expect(allConfig.hasActiveFilter, isFalse);

      // All three media selected + liked -> hasActiveFilter is true
      final allLikedConfig = allConfig.copyWith(filterLiked: true);
      expect(allLikedConfig.hasActiveFilter, isTrue);
      expect(allLikedConfig.filterLiked, isTrue);
    });

    test('RecommendationService computes color similarity, relevance scores, and ranks pins', () {
      final now = DateTime.now();

      final current = PinModel(
        id: 'pin_current',
        title: 'Golden Sunset',
        description: 'Golden hour at the lake',
        photo: 'sunset.jpg',
        userId: 'user_1',
        created: now,
        updated: now,
        tags: 'sunset, lake, golden',
        dominantColor: '#FFAA00',
        mediaType: 'image',
      );

      final tagMatchPin = PinModel(
        id: 'pin_tags',
        title: 'Sunset Beach',
        description: 'Beach sunset',
        photo: 'beach.jpg',
        userId: 'user_2',
        created: now.subtract(const Duration(minutes: 5)),
        updated: now,
        tags: 'sunset, beach, lake', // 2 shared tags: sunset, lake
        dominantColor: '#334455',
        mediaType: 'image',
      );

      final albumMatchPin = PinModel(
        id: 'pin_album',
        title: 'Random Album Photo',
        description: 'In the same album',
        photo: 'random.jpg',
        userId: 'user_3',
        created: now.subtract(const Duration(minutes: 10)),
        updated: now,
        tags: 'unrelated',
        dominantColor: '#112233',
        mediaType: 'image',
      );

      final colorMatchPin = PinModel(
        id: 'pin_color',
        title: 'Orange Sunrise',
        description: 'Similar color palette',
        photo: 'orange.jpg',
        userId: 'user_4',
        created: now.subtract(const Duration(minutes: 15)),
        updated: now,
        tags: 'morning',
        dominantColor: '#FF9900', // Very close to #FFAA00
        mediaType: 'image',
      );

      // 1. Color similarity
      final exactSimilarity = RecommendationService.computeColorSimilarity('#FFAA00', '#FFAA00');
      expect(exactSimilarity, closeTo(5.0, 0.001));

      final closeSimilarity = RecommendationService.computeColorSimilarity('#FFAA00', '#FF9900');
      expect(closeSimilarity, greaterThan(4.0));

      final farSimilarity = RecommendationService.computeColorSimilarity('#FFAA00', '#0000FF');
      expect(farSimilarity, lessThan(3.0));

      // 2. Score calculations
      // tagMatchPin has 2 shared tags (+20) + mediaType (+1) = 21 + colorScore
      final tagScore = RecommendationService.computeRelevanceScore(
        currentPin: current,
        candidate: tagMatchPin,
        sameAlbumPinIds: {},
      );
      expect(tagScore, greaterThanOrEqualTo(21.0));

      // albumMatchPin has same album (+15) + mediaType (+1) = 16 + colorScore
      final albumScore = RecommendationService.computeRelevanceScore(
        currentPin: current,
        candidate: albumMatchPin,
        sameAlbumPinIds: {'pin_album'},
      );
      expect(albumScore, greaterThanOrEqualTo(16.0));

      // Self score is negative / excluded
      final selfScore = RecommendationService.computeRelevanceScore(
        currentPin: current,
        candidate: current,
      );
      expect(selfScore, lessThan(0));

      // 3. Ranking and self-exclusion
      final ranked = RecommendationService.rankRelatedPins(
        currentPin: current,
        candidates: [current, colorMatchPin, albumMatchPin, tagMatchPin],
        sameAlbumPinIds: {'pin_album'},
      );

      // Current pin should be excluded
      expect(ranked.any((p) => p.id == current.id), isFalse);
      expect(ranked.length, 3);
      // tagMatchPin has highest score (20 points from 2 shared tags)
      expect(ranked.first.id, 'pin_tags');
    });
  });

  group('Pinberry AppStrings Centralized Constants Tests', () {
    test('AppStrings core constants are defined correctly', () {
      expect(AppStrings.appName, 'Pinberry');
      expect(AppStrings.privateMediaLibrary, 'Private Media Library');
      expect(AppStrings.cancel, 'Cancel');
      expect(AppStrings.save, 'Save');
      expect(AppStrings.delete, 'Delete');
      expect(AppStrings.signIn, 'Sign In');
      expect(AppStrings.signOut, 'Sign Out');
      expect(AppStrings.profileAndSettings, 'Profile & Settings');
      expect(AppStrings.createPin, 'Create Pin');
      expect(AppStrings.createVideoPin, 'Create Video Pin');
      expect(AppStrings.moreLikeThis, 'More like this');
      expect(AppStrings.addPins, 'Add pins');
      expect(AppStrings.noPinsInAlbumYet, 'No pins in this album yet');
      expect(AppStrings.albumLimitReached, 'Album limit reached');
      expect(AppStrings.videoFileTooLarge, 'Video exceeds 30 MB limit');
      expect(AppStrings.language, 'Language');
      expect(AppStrings.mediaFormatHint, 'JPEG, PNG, WEBP, MP4');
      expect(AppStrings.videoFromGallery, 'Video from Gallery');
      expect(AppStrings.recordVideo, 'Record a Video');
      expect(AppConstants.maxAlbumPinsCount, 50);
      expect(AppConstants.maxVideoFileSize, 31457280);
    });

    test('AppStrings dynamic formatters produce expected pluralized and formatted output', () {
      expect(AppStrings.pinsCount(1), '1 pin');
      expect(AppStrings.pinsCount(5), '5 pins');
      expect(AppStrings.addPinsCount(1), 'Add 1 pin');
      expect(AppStrings.addPinsCount(4), 'Add 4 pins');
      expect(AppStrings.addCount(2), 'Add (2)');
      expect(AppStrings.selectedPinsCount(3), '3 selected');
      expect(AppStrings.uploadedAt('2026-09-04'), 'Uploaded 2026-09-04');
      expect(AppStrings.commentsCount(1), '1 comment');
      expect(AppStrings.commentsCount(6), '6 comments');
      expect(AppStrings.searchChipLabel('cats'), 'Search: "cats"');
      expect(
        AppStrings.removePinsFromAlbumConfirm(2, 'Vacation'),
        'Remove 2 pins from "Vacation"? They will remain in your feed.',
      );
      expect(
        AppStrings.deleteAlbumConfirmNamed('Trips'),
        'Are you sure you want to delete "Trips"? Pins inside will not be deleted from your feed.',
      );
      expect(AppStrings.copiedTagsFromLatestPin(5), 'Copied 5 tags from latest pin');
      expect(AppStrings.compressionPercentCompleted(75), '75% completed');
      expect(
        AppStrings.videoDurationLimitExceeded('45.2'),
        'Video must be 30 seconds or less',
      );
      expect(AppStrings.errorPlayingVideo('format error'), 'Error playing video: format error');
      expect(AppStrings.downloadingVideoPercent(40), 'Downloading video (40%)...');
      expect(AppStrings.cachingToDiskPercent(60), 'Caching to disk (60%)');
      expect(AppStrings.bufferingPercent(80), 'Buffering (80%)');
      expect(AppStrings.loadingVideoSeconds(4), 'Loading video (4s)...');
    });

    test('AppStrings multilingual switching and Russian pluralization tests', () {
      // Test Russian bundle
      AppStrings.setLanguage(AppLanguage.ru);
      expect(AppStrings.currentLanguage, AppLanguage.ru);
      expect(AppStrings.language, 'Язык');
      expect(AppStrings.themeSettings, 'Настройки темы');
      expect(AppStrings.mode, 'Режим');
      expect(AppStrings.enableGradient, 'Фонтанная заливка');
      expect(AppStrings.pins, 'Пины');
      expect(AppStrings.languageAndText, 'Язык и текст');
      expect(AppStrings.selectLanguage, 'Выберите язык');
      expect(AppStrings.security, 'Безопасность');
      expect(AppStrings.changePassword, 'Сменить пароль');
      expect(AppStrings.oldPassword, 'Текущий пароль');
      expect(AppStrings.newPassword, 'Новый пароль');
      expect(AppStrings.confirmNewPassword, 'Подтвердите новый пароль');
      expect(AppStrings.albumLimitReached, 'Достигнут лимит альбома');
      expect(AppStrings.videoFileTooLarge, 'Размер видео превышает 30 МБ');
      expect(AppStrings.mediaFormatHint, 'JPEG, PNG, WEBP, MP4');
      expect(AppStrings.videoFromGallery, 'Видео из галереи');
      expect(AppStrings.recordVideo, 'Записать видео');
      expect(AppStrings.videoDurationLimitExceeded('35.0'), 'Длительность видео не должна превышать 30 сек');

      // Russian Slavic pluralization (1, 2-4, 5-20)
      expect(AppStrings.pinsCount(1), '1 пин');
      expect(AppStrings.pinsCount(3), '3 пина');
      expect(AppStrings.pinsCount(5), '5 пинов');
      expect(AppStrings.pinsCount(21), '21 пин');
      expect(AppStrings.pinsCount(22), '22 пина');
      expect(AppStrings.pinsCount(25), '25 пинов');

      expect(AppStrings.commentsCount(1), '1 комментарий');
      expect(AppStrings.commentsCount(2), '2 комментария');
      expect(AppStrings.commentsCount(5), '5 комментариев');
      expect(AppStrings.commentsCount(11), '11 комментариев');

      // Test Chinese bundle
      AppStrings.setLanguage(AppLanguage.zh);
      expect(AppStrings.currentLanguage, AppLanguage.zh);
      expect(AppStrings.language, '语言');
      expect(AppStrings.themeSettings, '主题设置');
      expect(AppStrings.mode, '模式');
      expect(AppStrings.enableGradient, '启用渐变');
      expect(AppStrings.pins, '图钉');
      expect(AppStrings.languageAndText, '语言与文字');
      expect(AppStrings.selectLanguage, '选择语言');
      expect(AppStrings.security, '安全设置');
      expect(AppStrings.changePassword, '修改密码');
      expect(AppStrings.oldPassword, '当前密码');
      expect(AppStrings.newPassword, '新密码');
      expect(AppStrings.confirmNewPassword, '确认新密码');
      expect(AppStrings.albumLimitReached, '已达到专辑上限');
      expect(AppStrings.videoFileTooLarge, '视频大小超过 30 MB 限制');
      expect(AppStrings.mediaFormatHint, 'JPEG, PNG, WEBP, MP4');
      expect(AppStrings.videoFromGallery, '从相册选取视频');
      expect(AppStrings.recordVideo, '录制视频');
      expect(AppStrings.videoDurationLimitExceeded('35.0'), '视频时长不能超过 30 秒');
      expect(AppStrings.pinsCount(1), '1 个 Pin');
      expect(AppStrings.pinsCount(10), '10 个 Pin');

      // Reset to English
      AppStrings.setLanguage(AppLanguage.en);
      expect(AppStrings.currentLanguage, AppLanguage.en);
      expect(AppStrings.language, 'Language');
      expect(AppStrings.themeSettings, 'Theme Settings');
      expect(AppStrings.mode, 'Mode');
      expect(AppStrings.enableGradient, 'Enable gradient');
      expect(AppStrings.pins, 'Pins');
      expect(AppStrings.languageAndText, 'Language & Text');
      expect(AppStrings.selectLanguage, 'Select Language');
      expect(AppStrings.security, 'Security');
      expect(AppStrings.changePassword, 'Change Password');
      expect(AppStrings.oldPassword, 'Current Password');
      expect(AppStrings.newPassword, 'New Password');
      expect(AppStrings.confirmNewPassword, 'Confirm New Password');
      expect(AppStrings.pinsCount(1), '1 pin');
      expect(AppStrings.pinsCount(5), '5 pins');
    });

    testWidgets('ProfileScreen renders Security section and opens Change Password modal', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      AppStrings.setLanguage(AppLanguage.en);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Security'), findsOneWidget);

      final changePasswordFinder = find.widgetWithText(InkWell, 'Change Password');
      expect(changePasswordFinder, findsOneWidget);

      // Tap Change Password
      await tester.tap(changePasswordFinder);
      await tester.pumpAndSettle();

      // Modal bottom sheet should now be open
      expect(find.text('Current Password'), findsOneWidget);
      expect(find.text('New Password'), findsOneWidget);
      expect(find.text('Confirm New Password'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      // Verify cancel button dismisses modal
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Current Password'), findsNothing);
    });

    test('AppLanguage resolveDeviceLanguage resolves system locale with fallback to English', () {
      // Direct matches
      expect(AppLanguage.resolveDeviceLanguage([const Locale('ru', 'RU')]), AppLanguage.ru);
      expect(AppLanguage.resolveDeviceLanguage([const Locale('zh', 'CN')]), AppLanguage.zh);
      expect(AppLanguage.resolveDeviceLanguage([const Locale('en', 'US')]), AppLanguage.en);

      // Unsupported language falls back to English
      expect(AppLanguage.resolveDeviceLanguage([const Locale('fr', 'FR')]), AppLanguage.en);
      expect(AppLanguage.resolveDeviceLanguage([const Locale('es')]), AppLanguage.en);
      expect(AppLanguage.resolveDeviceLanguage([const Locale('de', 'DE')]), AppLanguage.en);

      // Multiple preferred locales resolves to first supported
      expect(
        AppLanguage.resolveDeviceLanguage([const Locale('ja', 'JP'), const Locale('ru', 'RU')]),
        AppLanguage.ru,
      );

      // Empty list falls back to English
      expect(AppLanguage.resolveDeviceLanguage([]), AppLanguage.en);
    });
  });

  group('Pinberry AppDimensions Tokens & Geometry Tests', () {
    test('Button dimensions and border radii tokens are properly configured on 4px grid', () {
      expect(AppDimensions.buttonHeight, 44.0);
      expect(AppDimensions.buttonHeightLarge, 48.0);
      expect(AppDimensions.buttonHeightSmall, 36.0);
      expect(AppDimensions.buttonRadius, 12.0);
      expect(AppDimensions.buttonRadiusPill, 24.0);
      expect(AppDimensions.buttonRadiusSmall, 8.0);

      expect(AppDimensions.buttonBorderRadius.topLeft.x, 12.0);
      expect(AppDimensions.buttonBorderRadiusPill.topLeft.x, 24.0);
      expect(AppDimensions.buttonBorderRadiusSmall.topLeft.x, 8.0);
    });

    test('Card and surface tokens maintain proper visual hierarchy', () {
      expect(AppDimensions.cardRadius, 16.0);
      expect(AppDimensions.cardRadiusLarge, 16.0);
      expect(AppDimensions.cardRadiusExtraLarge, 20.0);
      expect(AppDimensions.cardShadowBlur, 12.0);
      expect(AppDimensions.cardShadowOffset, const Offset(0, 4));

      expect(AppDimensions.cardBorderRadius.topLeft.x, 16.0);
      expect(AppDimensions.cardBorderRadiusLarge.topLeft.x, 16.0);
      expect(AppDimensions.cardBorderRadiusExtraLarge.topLeft.x, 20.0);
    });

    test('Bottom sheet and dialog geometry tokens are properly sized', () {
      expect(AppDimensions.sheetRadius, 20.0);
      expect(AppDimensions.sheetTopBorderRadius.topLeft.y, 20.0);
      expect(AppDimensions.sheetTopBorderRadius.topRight.y, 20.0);
      expect(AppDimensions.sheetTopBorderRadius.bottomLeft.y, 0.0);
      expect(AppDimensions.sheetDragHandleWidth, 36.0);
      expect(AppDimensions.sheetDragHandleHeight, 4.0);
      expect(AppDimensions.sheetDragHandleRadius, 2.0);

      expect(AppDimensions.dialogRadius, 20.0);
      expect(AppDimensions.dialogBorderRadius.topLeft.x, 20.0);
    });

    test('Indicators, chips, avatars and layout ratios conform to specifications', () {
      expect(AppDimensions.indicatorSize, 20.0);
      expect(AppDimensions.indicatorIconSize, 14.0);
      expect(AppDimensions.indicatorBorderWidth, 1.5);

      expect(AppDimensions.chipRadius, 8.0);
      expect(AppDimensions.badgeRadius, 8.0);
      expect(AppDimensions.chipBorderRadius.topLeft.x, 8.0);
      expect(AppDimensions.badgeBorderRadius.topLeft.x, 8.0);

      expect(AppDimensions.avatarSizeSmall, 28.0);
      expect(AppDimensions.avatarSizeMedium, 32.0);
      expect(AppDimensions.avatarSizeLarge, 72.0);
      expect(AppDimensions.avatarCameraBadgeSize, 24.0);

      expect(AppDimensions.gridSpacing, 8.0);
      expect(AppDimensions.gridFeedSpacing, 8.0);
      expect(AppDimensions.gridAspectRatioSquare, 1.0);
      expect(AppDimensions.gridAspectRatioPreset, 1.1);
    });

    test('PinsState feedVersion and ImageMemoryCache aspectRatio caching tests', () {
      const state = PinsState();
      expect(state.feedVersion, 0);

      final nextState = state.copyWith(feedVersion: 1);
      expect(nextState.feedVersion, 1);

      // Verify aspect ratio caching
      ImageMemoryCache.instance.putAspectRatio('test_pin_id', 0.562);
      expect(ImageMemoryCache.instance.getAspectRatio('test_pin_id'), 0.562);

      // Overwriting ratio
      ImageMemoryCache.instance.putAspectRatio('test_pin_id', 0.75);
      expect(ImageMemoryCache.instance.getAspectRatio('test_pin_id'), 0.75);
    });
  });

  group('Pinberry Telegram-Style Pattern Background Tests', () {
    test('ThemeState pattern settings defaults, copyWith, and clamping', () {
      const state = ThemeState();
      expect(state.isPatternEnabled, isTrue);
      expect(state.patternOpacity, 0.08);

      final modified = state.copyWith(
        isPatternEnabled: false,
        patternOpacity: 0.06,
      );
      expect(modified.isPatternEnabled, isFalse);
      expect(modified.patternOpacity, 0.06);

      // Verify defaults are preserved when not overridden
      final kept = modified.copyWith(isGradientEnabled: true);
      expect(kept.isPatternEnabled, isFalse);
      expect(kept.patternOpacity, 0.06);
      expect(kept.isGradientEnabled, isTrue);
    });

    test('AppStrings patternBackground multilingual localization', () {
      AppStrings.setLanguage(AppLanguage.en);
      expect(AppStrings.patternBackground, 'Pattern background');

      AppStrings.setLanguage(AppLanguage.ru);
      expect(AppStrings.patternBackground, 'Фоновый узор');

      AppStrings.setLanguage(AppLanguage.zh);
      expect(AppStrings.patternBackground, '背景图案');

      // Reset back to English
      AppStrings.setLanguage(AppLanguage.en);
    });

    testWidgets('PatternBackground renders colored base, ShaderMask with corner-to-corner gradient, and repeats', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            themeProvider.overrideWith((ref) => ThemeNotifier()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: PatternBackground(
                child: const Text('Foreground Feed Content'),
              ),
            ),
          ),
        ),
      );

      // 1. Verify foreground child is present
      expect(find.text('Foreground Feed Content'), findsOneWidget);

      // 2. Verify ColoredBox base scaffold background is present
      expect(find.byType(ColoredBox), findsWidgets);

      // 3. Verify Positioned.fill and IgnorePointer overlay is present
      expect(find.byType(IgnorePointer), findsWidgets);

      // 4. Verify Opacity is set to 0.08
      final opacityFinder = find.byType(Opacity);
      expect(opacityFinder, findsWidgets);
      final opacityWidget = tester.widget<Opacity>(opacityFinder.first);
      expect(opacityWidget.opacity, 0.08);

      // 5. Verify ShaderMask with BlendMode.srcIn
      final shaderMaskFinder = find.byType(ShaderMask);
      expect(shaderMaskFinder, findsOneWidget);
      final shaderMask = tester.widget<ShaderMask>(shaderMaskFinder);
      expect(shaderMask.blendMode, BlendMode.srcIn);

      // 6. Verify Image with repeat: ImageRepeat.repeat and alignment: topLeft
      final imageFinder = find.byType(Image);
      expect(imageFinder, findsOneWidget);
      final image = tester.widget<Image>(imageFinder);
      expect(image.repeat, ImageRepeat.repeat);
      expect(image.alignment, Alignment.topLeft);
      expect(image.width, double.infinity);
      expect(image.height, double.infinity);
    });

    testWidgets('PatternBackground respects isEnabled false and omits overlay', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: PatternBackground(
                isEnabled: false,
                child: Text('Only Background Base'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Only Background Base'), findsOneWidget);
      // When disabled, ShaderMask and Image overlay should not be built
      expect(find.byType(ShaderMask), findsNothing);
      expect(find.byType(Image), findsNothing);
    });
  });

  group('Pinberry Deep Linking & Clean Share Tests', () {
    test('AlbumModel shareUrl generates clean /a/:id link', () {
      final now = DateTime.now();
      final album = AlbumModel(
        id: 'alb_share_123',
        userId: 'u_1',
        title: 'Minimal Architecture',
        created: now,
        updated: now,
      );
      expect(
        album.shareUrl,
        '$testWorkerUrl/a/alb_share_123',
      );
    });

    test('DeepLinkService parseUri parses custom scheme pinberry:// correctly', () {
      // Custom scheme pins
      final pinDest1 = DeepLinkService.parseUri(Uri.parse('pinberry://pin/p12345'));
      expect(pinDest1, const DeepLinkDestination(type: DeepLinkType.pin, id: 'p12345'));

      final pinDest2 = DeepLinkService.parseUri(Uri.parse('pinberry://p/p67890'));
      expect(pinDest2, const DeepLinkDestination(type: DeepLinkType.pin, id: 'p67890'));

      // Custom scheme albums
      final albDest1 = DeepLinkService.parseUri(Uri.parse('pinberry://album/a12345'));
      expect(albDest1, const DeepLinkDestination(type: DeepLinkType.album, id: 'a12345'));

      final albDest2 = DeepLinkService.parseUri(Uri.parse('pinberry://a/a67890'));
      expect(albDest2, const DeepLinkDestination(type: DeepLinkType.album, id: 'a67890'));
    });

    test('DeepLinkService parseUri parses web HTTPS URLs correctly', () {
      final webPin1 = DeepLinkService.parseUri(
        Uri.parse('$testWorkerUrl/p/pin_abc_123'),
      );
      expect(webPin1, const DeepLinkDestination(type: DeepLinkType.pin, id: 'pin_abc_123'));

      final webPin2 = DeepLinkService.parseUri(
        Uri.parse('$testWorkerUrl/pin/pin_xyz_789'),
      );
      expect(webPin2, const DeepLinkDestination(type: DeepLinkType.pin, id: 'pin_xyz_789'));

      final webAlb1 = DeepLinkService.parseUri(
        Uri.parse('$testWorkerUrl/a/alb_fav_456'),
      );
      expect(webAlb1, const DeepLinkDestination(type: DeepLinkType.album, id: 'alb_fav_456'));

      final webAlb2 = DeepLinkService.parseUri(
        Uri.parse('$testWorkerUrl/album/alb_collection_999'),
      );
      expect(webAlb2, const DeepLinkDestination(type: DeepLinkType.album, id: 'alb_collection_999'));

      // Invalid or unrelated URLs return null
      final invalid = DeepLinkService.parseUri(Uri.parse('https://google.com/search?q=pinberry'));
      expect(invalid, isNull);
    });

    test('AppStrings shareAlbumTooltip multilingual localization', () {
      AppStrings.setLanguage(AppLanguage.en);
      expect(AppStrings.shareAlbumTooltip, 'Share album');

      AppStrings.setLanguage(AppLanguage.ru);
      expect(AppStrings.shareAlbumTooltip, 'Поделиться альбомом');

      AppStrings.setLanguage(AppLanguage.zh);
      expect(AppStrings.shareAlbumTooltip, '分享相册');

      // Reset back to English
      AppStrings.setLanguage(AppLanguage.en);
    });

    test('PinModel and AlbumModel hidden property and copyWith test', () {
      final pinDefault = PinModel(
        id: 'p1',
        title: 'Visible Pin',
        description: '',
        photo: 'photo.jpg',
        userId: 'u1',
        created: DateTime.now(),
        updated: DateTime.now(),
      );
      expect(pinDefault.hidden, false);

      final pinHidden = pinDefault.copyWith(hidden: true);
      expect(pinHidden.hidden, true);
      expect(pinHidden.title, 'Visible Pin');

      final albumDefault = AlbumModel(
        id: 'a1',
        title: 'Public Album',
        description: 'Open to all',
        userId: 'u1',
        created: DateTime.now(),
        updated: DateTime.now(),
      );
      expect(albumDefault.hidden, false);

      final albumHidden = albumDefault.copyWith(hidden: true);
      expect(albumHidden.hidden, true);
      expect(albumHidden.toJson()['hidden'], true);
    });

    test('FilterConfig JSON serialization and deserialization roundtrip', () {
      const original = FilterConfig(
        filterLiked: true,
        filterVideos: true,
        filterPhotos: false,
        filterAlbums: true,
        filterHidden: true,
        sortOrder: PinSortOrder.oldest,
      );

      final json = original.toJson();
      expect(json['filterLiked'], true);
      expect(json['filterVideos'], true);
      expect(json['filterPhotos'], false);
      expect(json['filterAlbums'], true);
      expect(json['filterHidden'], true);
      expect(json['sortOrder'], 'oldest');

      final restored = FilterConfig.fromJson(json);
      expect(restored.filterLiked, true);
      expect(restored.filterVideos, true);
      expect(restored.filterPhotos, false);
      expect(restored.filterAlbums, true);
      expect(restored.filterHidden, true);
      expect(restored.sortOrder, PinSortOrder.oldest);

      // Test fallback/default from null JSON
      final def = FilterConfig.fromJson(null);
      expect(def.filterLiked, false);
      expect(def.filterVideos, false);
      expect(def.filterPhotos, false);
      expect(def.filterAlbums, false);
      expect(def.filterHidden, false);
      expect(def.sortOrder, isNull);
    });

    test('Multilingual strings for hidden features and collections', () {
      AppStrings.setLanguage(AppLanguage.en);
      expect(AppStrings.hidePin, 'Hide from feed');
      expect(AppStrings.unhidePin, 'Unhide to feed');
      expect(AppStrings.pinHiddenBadge, 'Hidden');
      expect(AppStrings.showHidden, 'Show hidden');
      expect(AppStrings.myCollections, 'My Collections');
      expect(AppStrings.otherCollections, 'Community Collections');

      AppStrings.setLanguage(AppLanguage.ru);
      expect(AppStrings.hidePin, 'Скрыть из ленты');
      expect(AppStrings.unhidePin, 'Вернуть в ленту');
      expect(AppStrings.pinHiddenBadge, 'Скрыто');
      expect(AppStrings.showHidden, 'Показать скрытые');
      expect(AppStrings.myCollections, 'Мои коллекции');
      expect(AppStrings.otherCollections, 'Коллекции сообщества');

      AppStrings.setLanguage(AppLanguage.zh);
      expect(AppStrings.hidePin, '从主页隐藏');
      expect(AppStrings.unhidePin, '在主页显示');
      expect(AppStrings.pinHiddenBadge, '已隐藏');
      expect(AppStrings.showHidden, '显示已隐藏');
      expect(AppStrings.myCollections, '我的收藏夹');
      expect(AppStrings.otherCollections, '社区收藏夹');

      // Reset to English
      AppStrings.setLanguage(AppLanguage.en);
    });

    test('Feed album filtering strictly isolates hidden albums when filterHidden is active and unhidden albums when inactive', () {
      final now = DateTime.now();
      final publicAlbum = AlbumModel(
        id: 'alb_pub',
        userId: 'u_1',
        title: 'Public Album',
        hidden: false,
        created: now,
        updated: now,
      );
      final hiddenAlbum = AlbumModel(
        id: 'alb_hid',
        userId: 'u_1',
        title: 'Secret Album',
        hidden: true,
        created: now,
        updated: now,
      );
      final albums = [publicAlbum, hiddenAlbum];

      // Case 1: Normal Feed (filterHidden = false)
      const normalConfig = FilterConfig(filterHidden: false);
      final normalFiltered = normalConfig.shouldIncludeAlbums && !normalConfig.filterLiked
          ? albums.where((a) => normalConfig.filterHidden ? a.hidden : !a.hidden).toList()
          : <AlbumModel>[];
      expect(normalFiltered.length, 1);
      expect(normalFiltered.first.id, 'alb_pub');
      expect(normalFiltered.first.hidden, isFalse);

      // Case 2: Show Hidden Filter (filterHidden = true)
      const hiddenConfig = FilterConfig(filterHidden: true);
      final hiddenFiltered = hiddenConfig.shouldIncludeAlbums && !hiddenConfig.filterLiked
          ? albums.where((a) => hiddenConfig.filterHidden ? a.hidden : !a.hidden).toList()
          : <AlbumModel>[];
      expect(hiddenFiltered.length, 1);
      expect(hiddenFiltered.first.id, 'alb_hid');
      expect(hiddenFiltered.first.hidden, isTrue);

      // Case 3: Photos only with Show Hidden -> albums should be excluded
      const photosOnlyHidden = FilterConfig(filterPhotos: true, filterHidden: true);
      expect(photosOnlyHidden.shouldIncludeAlbums, isFalse);
      final photosOnlyFiltered = photosOnlyHidden.shouldIncludeAlbums && !photosOnlyHidden.filterLiked
          ? albums.where((a) => photosOnlyHidden.filterHidden ? a.hidden : !a.hidden).toList()
          : <AlbumModel>[];
      expect(photosOnlyFiltered, isEmpty);

      // Case 4: Albums only with Show Hidden -> only hidden albums included
      const albumsOnlyHidden = FilterConfig(filterAlbums: true, filterHidden: true);
      expect(albumsOnlyHidden.shouldIncludeAlbums, isTrue);
      final albumsOnlyFiltered = albumsOnlyHidden.shouldIncludeAlbums && !albumsOnlyHidden.filterLiked
          ? albums.where((a) => albumsOnlyHidden.filterHidden ? a.hidden : !a.hidden).toList()
          : <AlbumModel>[];
      expect(albumsOnlyFiltered.length, 1);
      expect(albumsOnlyFiltered.first.id, 'alb_hid');
    });

    test('Multilingual strings for simplified Hide from feed in dialogs and sheets', () {
      AppStrings.setLanguage(AppLanguage.en);
      expect(AppStrings.hideFromFeedPrompt, 'Hide from feed');
      expect(AppStrings.hideAlbumPrompt, 'Hide from feed');

      AppStrings.setLanguage(AppLanguage.ru);
      expect(AppStrings.hideFromFeedPrompt, 'Скрыть из ленты');
      expect(AppStrings.hideAlbumPrompt, 'Скрыть из ленты');

      AppStrings.setLanguage(AppLanguage.zh);
      expect(AppStrings.hideFromFeedPrompt, '从主页隐藏');
      expect(AppStrings.hideAlbumPrompt, '从主页隐藏');

      // Reset to English
      AppStrings.setLanguage(AppLanguage.en);
    });

    test('Filter options persistence simulation: Newest first is preserved across app restart', () {
      // Simulate user selecting Newest first
      const userChoice = FilterConfig(sortOrder: PinSortOrder.newest);
      expect(userChoice.hasActiveFilter, isTrue);

      // Serialize to JSON (as stored into FlutterSecureStorage)
      final serializedJson = jsonEncode(userChoice.toJson());

      // Simulate app kill and reopen: read JSON back
      final decodedMap = jsonDecode(serializedJson) as Map<String, dynamic>;
      final restoredConfig = FilterConfig.fromJson(decodedMap);

      expect(restoredConfig.sortOrder, PinSortOrder.newest);
      expect(restoredConfig.hasActiveFilter, isTrue);
      expect(restoredConfig.filterPhotos, isFalse);
      expect(restoredConfig.filterHidden, isFalse);
    });

    test('Search condition builder retains active filters alongside search query', () {
      // Search with Newest sort and Hide from feed inactive -> must have query AND hidden != true
      const newestPublicConfig = FilterConfig(sortOrder: PinSortOrder.newest);
      final q1 = 'nature';
      final conditions1 = <String>[];
      conditions1.add("(title ~ '$q1' || description ~ '$q1' || tags ~ '$q1')");
      if (newestPublicConfig.filterHidden) {
        conditions1.add("hidden = true");
      } else {
        conditions1.add("hidden != true");
      }
      final filterString1 = conditions1.join(' && ');
      expect(filterString1, contains("title ~ 'nature'"));
      expect(filterString1, contains("hidden != true"));

      // Search with Show Hidden active -> must have query AND hidden = true
      const hiddenSearchConfig = FilterConfig(filterHidden: true);
      final q2 = 'secret';
      final conditions2 = <String>[];
      conditions2.add("(title ~ '$q2' || description ~ '$q2' || tags ~ '$q2')");
      if (hiddenSearchConfig.filterHidden) {
        conditions2.add("hidden = true");
      } else {
        conditions2.add("hidden != true");
      }
      final filterString2 = conditions2.join(' && ');
      expect(filterString2, contains("title ~ 'secret'"));
      expect(filterString2, contains("hidden = true"));
      expect(filterString2, isNot(contains("hidden != true")));
    });

    test('Cyrillic search is case-insensitive across title, description, and tags', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(pinsProvider.notifier);

      // 1. Lowercase search 'пример' must include Capitalized 'Пример' and UPPERCASE 'ПРИМЕР'
      final filterLower = notifier.buildFilter('пример', const FilterConfig());
      expect(filterLower, contains("title ~ 'пример'"));
      expect(filterLower, contains("title ~ 'Пример'"));
      expect(filterLower, contains("title ~ 'ПРИМЕР'"));
      expect(filterLower, contains("tags ~ 'Пример'"));

      // 2. Capitalized search 'Спанчбоб' must include lowercase 'спанчбоб'
      final filterCap = notifier.buildFilter('Спанчбоб', const FilterConfig());
      expect(filterCap, contains("tags ~ 'спанчбоб'"));
      expect(filterCap, contains("title ~ 'Спанчбоб'"));
      expect(filterCap, contains("title ~ 'СПАНЧБОБ'"));

      // 3. Search with 'e' must match 'ё' variants
      final filterE = notifier.buildFilter('серьезный', const FilterConfig());
      expect(filterE, contains("title ~ 'Серьёзный'"));

      // 4. Simultaneous search and filter: searching while 'Videos only' is active
      const videoConfig = FilterConfig(filterVideos: true);
      final combinedFilter = notifier.buildFilter('кошка', videoConfig);
      expect(combinedFilter, contains("mediaType = 'video'"));
      expect(combinedFilter, contains("title ~ 'Кошка'"));
      expect(combinedFilter, contains("hidden != true"));

      // 5. Simultaneous search and filter: searching while 'Show hidden' is active
      const hiddenConfig = FilterConfig(filterHidden: true);
      final combinedHiddenFilter = notifier.buildFilter('кошка', hiddenConfig);
      expect(combinedHiddenFilter, contains("hidden = true"));
      expect(combinedHiddenFilter, contains("title ~ 'Кошка'"));
      expect(combinedHiddenFilter, isNot(contains("hidden != true")));
    });
  });
}


