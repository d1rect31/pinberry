import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import '../models/album_model.dart';
import '../models/pin_model.dart';
import '../providers/albums_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import 'album_editor_dialog.dart';
import 'ui/app_button.dart';
import 'ui/app_controls.dart';
import 'ui/app_modal_sheet.dart';

class SaveToAlbumSheet extends ConsumerStatefulWidget {
  final PinModel pin;

  const SaveToAlbumSheet({super.key, required this.pin});

  static Future<void> show(BuildContext context, {required PinModel pin}) {
    return AppModalSheet.show<void>(
      context,
      builder: (_) => SaveToAlbumSheet(pin: pin),
    );
  }

  @override
  ConsumerState<SaveToAlbumSheet> createState() => _SaveToAlbumSheetState();
}

class _SaveToAlbumSheetState extends ConsumerState<SaveToAlbumSheet> {
  final Set<String> _pendingAlbumIds = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(albumsProvider.notifier).fetchAllAlbums();
    });
  }

  Widget _buildAlbumTile({
    required AlbumModel album,
    required bool isDark,
    required Color primaryColor,
  }) {
    final isInAlbum = album.pinIds.contains(widget.pin.id);
    final isBusy = _pendingAlbumIds.contains(album.id);
    final primaryText = AppPalette.textPrimary(isDark);
    final secondaryText = AppPalette.textSecondary(isDark);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppDimensions.buttonBorderRadius,
        onTap: isBusy
            ? null
            : () async {
                if (!isInAlbum &&
                    album.pinIds.length >= AppConstants.maxAlbumPinsCount) {
                  HapticFeedback.heavyImpact();
                  AppSnackBar.show(
                    context,
                    AppStrings.albumLimitReached,
                    isError: true,
                  );
                  return;
                }

                HapticFeedback.selectionClick();
                setState(() => _pendingAlbumIds.add(album.id));

                await ref.read(albumsProvider.notifier).togglePinInAlbum(
                  albumId: album.id,
                  pinId: widget.pin.id,
                );

                if (mounted) {
                  setState(() => _pendingAlbumIds.remove(album.id));
                }
              },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isInAlbum
                ? primaryColor.withValues(alpha: isDark ? 0.16 : 0.12)
                : AppPalette.raised(isDark),
            borderRadius: AppDimensions.buttonBorderRadius,
          ),
          child: Row(
            children: [
              Icon(
                isInAlbum
                    ? Icons.folder_special_rounded
                    : Icons.folder_outlined,
                color: isInAlbum ? primaryColor : secondaryText,
                size: AppDimensions.iconLarge,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            album.title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: primaryText,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (album.hidden) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.visibility_off_outlined,
                            size: 14,
                            color: AppPalette.warning(isDark),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppStrings.pinsCount(album.pinIds.length),
                      style: TextStyle(
                        fontSize: 12,
                        color: secondaryText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (isBusy)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                AppCheckIndicator(isChecked: isInAlbum),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String text, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppPalette.textMuted(isDark),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeState = ref.watch(themeProvider);
    final albumsState = ref.watch(albumsProvider);
    final currentUserId = ref.watch(authProvider).user?.id;
    final userAlbums = albumsState.userAlbums;
    final otherAlbums = albumsState.allAlbums
        .where((a) => a.userId != currentUserId)
        .toList();

    return AppModalSheet(
      title: AppStrings.saveToCollection,
      icon: Icons.bookmark_add_outlined,
      maxHeightFraction: 0.76,
      trailing: AppButton.ghost(
        label: AppStrings.newAction,
        icon: Icons.add_rounded,
        size: AppButtonSize.small,
        onPressed: () async {
          final result = await AlbumEditorDialog.show(context);
          if (result != null && mounted) {
            final newAlbum = await ref.read(albumsProvider.notifier).createAlbum(
              title: result['title']!,
              description: result['description'] ?? '',
              hidden: result['hidden'] == 'true',
            );
            if (newAlbum != null && mounted) {
              await ref.read(albumsProvider.notifier).togglePinInAlbum(
                albumId: newAlbum.id,
                pinId: widget.pin.id,
              );
            }
          }
        },
      ),
      child: (albumsState.isLoading && userAlbums.isEmpty && otherAlbums.isEmpty)
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: themeState.primaryColor,
                  ),
                ),
              ),
            )
          : (userAlbums.isEmpty && otherAlbums.isEmpty)
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.collections_bookmark_outlined,
                    size: AppDimensions.iconHero,
                    color: AppPalette.textMuted(isDark),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppStrings.noCollectionsYet,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppPalette.textPrimary(isDark),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppStrings.createCollectionPrompt,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppPalette.textSecondary(isDark),
                    ),
                  ),
                ],
              ),
            )
          : ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              children: [
                if (userAlbums.isNotEmpty) ...[
                  _buildSectionLabel(AppStrings.myCollections, isDark),
                  for (final album in userAlbums) ...[
                    _buildAlbumTile(
                      album: album,
                      isDark: isDark,
                      primaryColor: themeState.primaryColor,
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
                if (otherAlbums.isNotEmpty) ...[
                  _buildSectionLabel(AppStrings.otherCollections, isDark),
                  for (final album in otherAlbums) ...[
                    _buildAlbumTile(
                      album: album,
                      isDark: isDark,
                      primaryColor: themeState.primaryColor,
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ],
            ),
    );
  }
}
