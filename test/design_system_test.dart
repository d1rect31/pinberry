import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinberry/widgets/ui/app_button.dart';
import 'package:pinberry/widgets/ui/app_controls.dart';
import 'package:pinberry/widgets/ui/app_dialog.dart';
import 'package:pinberry/widgets/ui/app_modal_sheet.dart';
import 'package:pinberry/widgets/ui/glass_surface.dart';

void main() {
  group('Unified Design System Widget Tests', () {
    testWidgets('AppButton renders variants and fires onPressed', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  AppButton.primary(
                    label: 'Save',
                    icon: Icons.check_rounded,
                    onPressed: () => tapped++,
                  ),
                  AppButton.secondary(
                    label: 'Cancel',
                    onPressed: () => tapped++,
                  ),
                  AppButton.destructive(
                    label: 'Delete',
                    onPressed: () => tapped++,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Save'));
      await tester.tap(find.text('Cancel'));
      await tester.tap(find.text('Delete'));
      expect(tapped, 3);
    });

    testWidgets('GlassSurface and GlassAppBar render cleanly in light and dark mode', (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: Scaffold(
                extendBodyBehindAppBar: true,
                appBar: const GlassAppBar(title: Text('Pinberry')),
                body: const Center(
                  child: GlassSurface(
                    padding: EdgeInsets.all(16),
                    child: Text('Frosted'),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.text('Pinberry'), findsOneWidget);
        expect(find.text('Frosted'), findsOneWidget);
      }
    });

    testWidgets('AppDialog and AppModalSheet render unified chrome', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    ElevatedButton(
                      onPressed: () => AppDialog.show(
                        context,
                        builder: (_) => AppDialog(
                          title: 'Confirm Action',
                          content: const Text('Proceed?'),
                          actions: [
                            AppButton.ghost(
                              label: 'No',
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                      ),
                      child: const Text('Open Dialog'),
                    ),
                    ElevatedButton(
                      onPressed: () => AppModalSheet.show(
                        context,
                        builder: (_) => const AppModalSheet(
                          title: 'Sheet Title',
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('Sheet Body'),
                          ),
                        ),
                      ),
                      child: const Text('Open Sheet'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm Action'), findsOneWidget);
      expect(find.text('Proceed?'), findsOneWidget);
      await tester.tap(find.text('No'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();
      expect(find.text('Sheet Title'), findsOneWidget);
      expect(find.text('Sheet Body'), findsOneWidget);
    });

    testWidgets('AppCheckRow and AppTagChip render and handle taps', (tester) async {
      var checked = false;
      var removed = false;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  AppCheckRow(
                    title: 'Photos',
                    icon: Icons.image_rounded,
                    isChecked: true,
                    checkmarkLeading: true,
                    filled: true,
                    onTap: () => checked = true,
                  ),
                  AppTagChip(
                    label: 'design',
                    onRemove: () => removed = true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Photos'));
      await tester.tap(find.byIcon(Icons.close_rounded));
      expect(checked, isTrue);
      expect(removed, isTrue);
    });

    testWidgets('GlassSurface border styles, GlassActionPill, and borderless AppSectionCard render cleanly', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(
              body: BackdropGroup(
                child: const Column(
                  children: [
                    GlassSurface(
                      borderStyle: GlassBorderStyle.gradient,
                      child: Text('Gradient Edge'),
                    ),
                    GlassSurface(
                      borderStyle: GlassBorderStyle.none,
                      child: Text('Borderless Glass'),
                    ),
                    GlassActionPill(
                      children: [
                        Icon(Icons.favorite_border_rounded),
                        Icon(Icons.share_outlined),
                      ],
                    ),
                    AppSectionCard(
                      child: Text('Slate Card'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Gradient Edge'), findsOneWidget);
      expect(find.text('Borderless Glass'), findsOneWidget);
      expect(find.byType(GlassActionPill), findsOneWidget);
      expect(find.text('Slate Card'), findsOneWidget);

      final cardContainer = tester.widget<Container>(
        find.descendant(
          of: find.byType(AppSectionCard),
          matching: find.byType(Container),
        ).first,
      );
      final decoration = cardContainer.decoration! as BoxDecoration;
      expect(decoration.border, isNull);
    });
  });
}
