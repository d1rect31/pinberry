import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinberry/core/app_strings.dart';
import 'package:pinberry/core/pocketbase_client.dart';
import 'package:pinberry/core/theme.dart';
import 'package:pinberry/models/upload_draft_item.dart';
import 'package:pinberry/screens/upload_screen.dart';
import 'package:pinberry/services/image_crop_service.dart';
import 'package:pinberry/widgets/ui/telegram_radial_progress.dart';
import 'package:pocketbase/pocketbase.dart';

UploadDraftItem _draft({String title = '', List<String>? tags}) =>
    UploadDraftItem(
      id: 'id_${title.hashCode}',
      isVideo: false,
      imageBytes: Uint8List.fromList(const [0, 1, 2]),
      imageName: 'photo.jpg',
      title: title,
      tags: tags,
    );

void main() {
  setUpAll(() {
    PocketBaseService.initializeForTesting(PocketBase('https://pb.example.test'));
    AppStrings.setLanguage(AppLanguage.en);
  });

  group('Multi-Upload Draft Helpers', () {
    test('isVideoFilename detects MIME types and extensions accurately', () {
      expect(isVideoFilename('clip.mp4'), isTrue);
      expect(isVideoFilename('movie.MOV'), isTrue);
      expect(isVideoFilename('noext', mimeType: 'video/mp4'), isTrue);
      expect(isVideoFilename('photo.jpg'), isFalse);
      expect(isVideoFilename('photo.png', mimeType: 'image/png'), isFalse);
    });

    test('findFirstMissingTitleIndex enforces strict per-item titles', () {
      expect(findFirstMissingTitleIndex([]), -1);
      expect(
        findFirstMissingTitleIndex([_draft(title: 'A'), _draft(title: 'B')]),
        -1,
      );
      expect(
        findFirstMissingTitleIndex([_draft(title: 'A'), _draft(title: '   ')]),
        1,
      );
      expect(
        findFirstMissingTitleIndex([_draft(), _draft(title: 'B')]),
        0,
      );
    });

    test('aggregateBatchRecentTags ranks shared tags first and caps at 12', () {
      final result = aggregateBatchRecentTags([
        ['minimal', 'glass', 'blue'],
        ['glass', 'studio', 'minimal'],
        ['minimal', 'warm'],
      ]);
      expect(result.first, 'minimal'); // 3x
      expect(result[1], 'glass'); // 2x
      expect(result.toSet().length, result.length);

      final big = aggregateBatchRecentTags([
        List.generate(20, (i) => 'tag$i'),
      ]);
      expect(big.length, 12);
    });

    test('shouldSkipVideoCompression bypasses transcoding for <= 15 MB clips', () {
      expect(shouldSkipVideoCompression(5507741), isTrue); // 5.25 MB OBS clip
      expect(shouldSkipVideoCompression(15 * 1024 * 1024), isTrue);
      expect(shouldSkipVideoCompression(16 * 1024 * 1024), isFalse);
    });
  });

  group('TelegramRadialProgress', () {
    testWidgets('renders progress states and triggers onCancel', (tester) async {
      var cancelled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: TelegramRadialProgress(
                progress: 0.5,
                size: 56,
                onCancel: () => cancelled = true,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      await tester.tap(find.byType(TelegramRadialProgress));
      expect(cancelled, isTrue);
    });
  });

  group('UploadScreen UI', () {
    testWidgets('empty state renders clean actions without clutter text',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: UploadScreen(autoOpenGallery: false),
          ),
        ),
      );
      await tester.pump();

      expect(find.text(AppStrings.addMedia), findsOneWidget);
      expect(find.text(AppStrings.openGallery), findsOneWidget);
      expect(find.text(AppStrings.camera), findsOneWidget);
      expect(find.text(AppStrings.video), findsOneWidget);
      expect(find.textContaining('Optional'), findsNothing);
      expect(find.textContaining('auto-fills'), findsNothing);
    });
  });

  group('ImageCropService', () {
    test('normalizedCroppedFileName switches extensions cleanly', () {
      expect(
        ImageCropService.normalizedCroppedFileName('photo.webp',
            preservePng: false),
        'photo.jpg',
      );
      expect(
        ImageCropService.normalizedCroppedFileName('sticker.png',
            preservePng: true),
        'sticker.png',
      );
      expect(
        ImageCropService.normalizedCroppedFileName('noext', preservePng: false),
        'noext.jpg',
      );
      expect(
        ImageCropService.normalizedCroppedFileName('   ', preservePng: true),
        'cropped.png',
      );
    });

    test('UploadDraftItem keeps originalImageBytes separate from imageBytes',
        () {
      final original = Uint8List.fromList(const [1, 2, 3]);
      final draft = UploadDraftItem(
        id: 'crop_1',
        isVideo: false,
        imageBytes: original,
        imageName: 'pic.jpg',
      );
      expect(draft.originalImageBytes, same(original));

      draft.imageBytes = Uint8List.fromList(const [4, 5, 6]);
      expect(draft.originalImageBytes, equals(const [1, 2, 3]));
      expect(draft.imageBytes, equals(const [4, 5, 6]));
    });

    testWidgets(
        'buildCupertinoCropperTheme matches Material font, palette, and letterSpacing',
        (tester) async {
      const accent = Color(0xFF4F8EF7);
      late CupertinoThemeData builtTheme;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            textTheme: const TextTheme(
              bodyMedium: TextStyle(fontFamily: 'CustomTestFont'),
            ),
          ),
          home: Builder(
            builder: (context) {
              builtTheme = ImageCropService.buildCupertinoCropperTheme(
                context,
                accentColor: accent,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(builtTheme.scaffoldBackgroundColor, AppPalette.backgroundDark);
      expect(builtTheme.barBackgroundColor, AppPalette.surfaceDark);
      expect(builtTheme.primaryColor, accent);
      expect(builtTheme.textTheme.textStyle.fontFamily, 'CustomTestFont');
      expect(builtTheme.textTheme.actionTextStyle.fontFamily, 'CustomTestFont');
      expect(
        builtTheme.textTheme.navActionTextStyle.fontFamily,
        'CustomTestFont',
      );
      expect(builtTheme.textTheme.textStyle.letterSpacing, 0.0);
      expect(builtTheme.textTheme.actionTextStyle.letterSpacing, 0.0);
      expect(builtTheme.textTheme.navActionTextStyle.letterSpacing, 0.0);
    });
  });
}
