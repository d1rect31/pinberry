import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinberry/core/app_strings.dart';
import 'package:pinberry/core/constants.dart';
import 'package:pinberry/core/pocketbase_client.dart';
import 'package:pinberry/core/server_config.dart';
import 'package:pinberry/models/pin_model.dart';
import 'package:pinberry/providers/server_config_provider.dart';
import 'package:pinberry/screens/login_screen.dart';
import 'package:pinberry/screens/profile_screen.dart';
import 'package:pinberry/services/deep_link_service.dart';
import 'package:pinberry/widgets/server_details_sheet.dart';
import 'package:pocketbase/pocketbase.dart';

class _StubServerConfigNotifier extends ServerConfigNotifier {
  _StubServerConfigNotifier(ServerConfigState initial) : super() {
    state = initial;
  }

  @override
  Future<void> refreshDetails() async {}
}

void main() {
  setUpAll(() {
    PocketBaseService.initializeForTesting(PocketBase('https://pb.example.test'));
    AppStrings.setLanguage(AppLanguage.en);
  });

  group('ServerConfig & Fallback Routing', () {
    test('normalizeUrl and isValidUrl handle valid and invalid inputs', () {
      expect(ServerConfig.normalizeUrl('  https://pb.example.test///  '), 'https://pb.example.test');
      expect(ServerConfig.isValidUrl('https://pb.example.test'), isTrue);
      expect(ServerConfig.isValidUrl('http://192.168.1.50:8090'), isTrue);
      expect(ServerConfig.isValidUrl('ws://pb.example.test'), isFalse);
      expect(ServerConfig.isValidUrl('not a url'), isFalse);
      expect(ServerConfig.isValidUrl(''), isFalse);
    });

    test('PinModel switches videoUrl between Worker edge cache and direct PocketBase', () {
      final pin = PinModel(
        id: 'pin1',
        title: 'Clip',
        description: '',
        photo: 'thumb.jpg',
        video: 'clip.mp4',
        mediaType: 'video',
        userId: 'u1',
        created: DateTime(2026, 1, 1),
        updated: DateTime(2026, 1, 1),
      );

      AppConstants.setPrimaryServerUrl('https://gateway.example.test');
      AppConstants.setActiveBaseUrl('https://gateway.example.test');

      // Direct PocketBase (no Worker)
      AppConstants.setServerCapabilities(
        ServerCapabilities(
          isCloudflareWorker: false,
          supportsShareLinks: false,
          supportsEdgeVideo: false,
          supportsAiTagging: false,
          checkedAt: DateTime(2026, 1, 1),
        ),
      );
      expect(pin.videoUrl, 'https://gateway.example.test/api/files/pins/pin1/clip.mp4');

      // Worker enabled
      AppConstants.setServerCapabilities(
        ServerCapabilities(
          isCloudflareWorker: true,
          supportsShareLinks: true,
          supportsEdgeVideo: true,
          supportsAiTagging: true,
          checkedAt: DateTime(2026, 1, 1),
        ),
      );
      expect(pin.videoUrl, 'https://gateway.example.test/i/pin1/clip.mp4');
      expect(pin.shareUrl, 'https://gateway.example.test/p/pin1');
    });

    test('DeepLinkService rejects malformed or traversal IDs', () {
      expect(DeepLinkService.parseUri(Uri.parse('pinberry://pin/abc_123')), isNotNull);
      expect(DeepLinkService.parseUri(Uri.parse('pinberry://pin/a..b')), isNull);
      expect(DeepLinkService.parseUri(Uri.parse('pinberry://pin/a/b')), isNull);
      expect(DeepLinkService.parseUri(Uri.parse('https://example.test/p/bad%20id')), isNull);
      expect(DeepLinkService.parseUri(Uri.parse('https://example.test/p/${'a' * 40}')), isNull);
    });
  });

  group('Server Config & Details UI', () {
    testWidgets('LoginScreen shows grayed-out Advanced link and opens ServerConfigSheet', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            serverConfigProvider.overrideWith(
              (_) => _StubServerConfigNotifier(const ServerConfigState()),
            ),
          ],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );
      await tester.pump();

      final advFinder = find.text(AppStrings.advanced);
      expect(advFinder, findsOneWidget);

      await tester.tap(advFinder);
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.serverConfiguration), findsOneWidget);
      expect(find.text(AppStrings.serverUrl), findsOneWidget);
      expect(find.text(AppStrings.localLanUrlOptional), findsOneWidget);
    });

    testWidgets('ProfileScreen disables Auto-tagging without Worker and shows Server details row', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            serverConfigProvider.overrideWith(
              (_) => _StubServerConfigNotifier(
                ServerConfigState(
                  config: const ServerConfig(primaryUrl: 'https://pb.example.test'),
                  capabilities: ServerCapabilities(
                    isCloudflareWorker: false,
                    supportsShareLinks: false,
                    supportsEdgeVideo: false,
                    supportsAiTagging: false,
                    backendProvider: 'PocketBase',
                    connectionType: 'Remote HTTPS',
                    activeUrl: 'https://pb.example.test',
                    resolvedIp: '203.0.113.10',
                    latencyMs: 24,
                    isReachable: true,
                    checkedAt: DateTime(2026, 1, 1),
                  ),
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pump();

      expect(find.text(AppStrings.requiresCloudflareWorker), findsOneWidget);
      expect(find.text(AppStrings.serverDetails), findsOneWidget);

      await tester.tap(find.text(AppStrings.serverDetails));
      await tester.pumpAndSettle();

      expect(find.byType(ServerDetailsSheet), findsOneWidget);
      expect(find.text('PocketBase'), findsWidgets);
      expect(find.text('203.0.113.10'), findsOneWidget);
      expect(find.text(AppStrings.changeServer), findsOneWidget);
    });
  });
}
