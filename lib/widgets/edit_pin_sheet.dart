import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_dimensions.dart';
import '../core/app_strings.dart';
import '../core/theme.dart';
import '../models/pin_model.dart';
import '../providers/albums_provider.dart';
import '../providers/pins_provider.dart';
import 'album_editor_dialog.dart';
import 'ui/app_button.dart';
import 'ui/app_controls.dart';
import 'ui/app_modal_sheet.dart';

class EditPinSheet extends ConsumerStatefulWidget {
  final PinModel pin;

  const EditPinSheet({super.key, required this.pin});

  static Future<PinModel?> show(
    BuildContext context, {
    required PinModel pin,
  }) {
    return AppModalSheet.show<PinModel>(
      context,
      builder: (_) => EditPinSheet(pin: pin),
    );
  }

  @override
  ConsumerState<EditPinSheet> createState() => _EditPinSheetState();
}

class _EditPinSheetState extends ConsumerState<EditPinSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  late final TextEditingController _tagInputController;
  late final List<String> _tags;
  late final Set<String> _selectedAlbumIds;
  late bool _isHidden;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.pin.title);
    _descController = TextEditingController(text: widget.pin.description);
    _tagInputController = TextEditingController();
    _tags = List<String>.from(widget.pin.tagList);
    _isHidden = widget.pin.hidden;

    final userAlbums = ref.read(albumsProvider).userAlbums;
    _selectedAlbumIds = userAlbums
        .where((a) => a.pinIds.contains(widget.pin.id))
        .map((a) => a.id)
        .toSet();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _tagInputController.dispose();
    super.dispose();
  }

  void _addTag(String raw) {
    final clean = raw.trim().replaceAll(',', '').toLowerCase();
    if (clean.isNotEmpty && !_tags.contains(clean)) {
      setState(() => _tags.add(clean));
      _tagInputController.clear();
    }
  }

  void _removeTag(String tag) {
    setState(() => _tags.remove(tag));
  }

  Future<void> _handleSave() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      AppSnackBar.show(context, AppStrings.enterTitleForPin, isError: true);
      return;
    }

    setState(() => _isSaving = true);

    final updatedPin = await ref.read(pinsProvider.notifier).updatePin(
      pinId: widget.pin.id,
      title: title,
      description: _descController.text.trim(),
      tags: _tags.join(', '),
      hidden: _isHidden,
    );

    await ref.read(albumsProvider.notifier).syncPinAlbums(
      pinId: widget.pin.id,
      targetAlbumIds: _selectedAlbumIds,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (updatedPin != null) {
      Navigator.of(context).pop(updatedPin);
      AppSnackBar.show(context, AppStrings.pinUpdated, isSuccess: true);
    } else {
      AppSnackBar.show(context, AppStrings.pinUpdateFailed, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final userAlbums = ref.watch(albumsProvider).userAlbums;
    final primaryText = AppPalette.textPrimary(isDark);
    final secondaryText = AppPalette.textSecondary(isDark);

    return AppModalSheet(
      title: AppStrings.editPinTitle,
      maxHeightFraction: 0.88,
      leading: AppButton.ghost(
        label: AppStrings.cancel,
        size: AppButtonSize.small,
        onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
      ),
      trailing: AppButton.primary(
        label: AppStrings.save,
        size: AppButtonSize.small,
        isLoading: _isSaving,
        onPressed: _isSaving ? null : _handleSave,
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.pinTitleLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: secondaryText,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _titleController,
              style: TextStyle(color: primaryText, fontSize: 14),
              decoration: InputDecoration(hintText: AppStrings.pinTitleHint),
            ),
            const SizedBox(height: 16),

            Text(
              AppStrings.pinDescriptionLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: secondaryText,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _descController,
              maxLines: 3,
              minLines: 2,
              style: TextStyle(color: primaryText, fontSize: 14),
              decoration: InputDecoration(
                hintText: AppStrings.pinDescriptionHint,
              ),
            ),
            const SizedBox(height: 16),

            Text(
              AppStrings.pinTagsLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: secondaryText,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _tagInputController,
                    style: TextStyle(color: primaryText, fontSize: 14),
                    onSubmitted: _addTag,
                    decoration: InputDecoration(
                      hintText: AppStrings.pinTagsHint,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: AppDimensions.buttonHeight,
                  child: AppButton.secondary(
                    label: AppStrings.add,
                    icon: Icons.add_rounded,
                    onPressed: () => _addTag(_tagInputController.text),
                  ),
                ),
              ],
            ),
            if (_tags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: AppDimensions.tagSpacing,
                runSpacing: AppDimensions.tagRunSpacing,
                children: _tags
                    .map(
                      (tag) => AppTagChip(
                        label: tag,
                        onRemove: () => _removeTag(tag),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: 20),

            AppCheckRow(
              title: AppStrings.hideFromFeedPrompt,
              icon: Icons.visibility_off_outlined,
              isChecked: _isHidden,
              filled: true,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _isHidden = !_isHidden);
              },
            ),
            const SizedBox(height: 24),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppStrings.collectionsAlbums,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: secondaryText,
                  ),
                ),
                AppButton.ghost(
                  label: AppStrings.newAlbum,
                  icon: Icons.add_rounded,
                  size: AppButtonSize.small,
                  onPressed: () async {
                    final result = await AlbumEditorDialog.show(context);
                    if (result != null && mounted) {
                      final newAlbum =
                          await ref.read(albumsProvider.notifier).createAlbum(
                        title: result['title']!,
                        description: result['description'] ?? '',
                        hidden: result['hidden'] == 'true',
                      );
                      if (newAlbum != null && mounted) {
                        setState(() => _selectedAlbumIds.add(newAlbum.id));
                      }
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (userAlbums.isEmpty)
              Container(
                width: double.infinity,
                padding: AppDimensions.cardPadding,
                decoration: BoxDecoration(
                  color: AppPalette.raised(isDark),
                  borderRadius: AppDimensions.buttonBorderRadius,
                ),
                child: Text(
                  AppStrings.noAlbumsPromptEdit,
                  style: TextStyle(color: secondaryText, fontSize: 13),
                ),
              )
            else
              Column(
                children: [
                  for (var i = 0; i < userAlbums.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    AppCheckRow(
                      title: userAlbums[i].title,
                      icon: _selectedAlbumIds.contains(userAlbums[i].id)
                          ? Icons.folder_special_rounded
                          : Icons.folder_outlined,
                      isChecked: _selectedAlbumIds.contains(userAlbums[i].id),
                      filled: true,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        final id = userAlbums[i].id;
                        setState(() {
                          if (_selectedAlbumIds.contains(id)) {
                            _selectedAlbumIds.remove(id);
                          } else {
                            _selectedAlbumIds.add(id);
                          }
                        });
                      },
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}
