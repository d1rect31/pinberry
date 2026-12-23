import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_strings.dart';
import '../core/theme.dart';
import '../models/album_model.dart';
import 'ui/app_button.dart';
import 'ui/app_controls.dart';
import 'ui/app_dialog.dart';

class AlbumEditorDialog extends StatefulWidget {
  final AlbumModel? existingAlbum;

  const AlbumEditorDialog({super.key, this.existingAlbum});

  static Future<Map<String, String>?> show(
    BuildContext context, {
    AlbumModel? existingAlbum,
  }) async {
    return AppDialog.show<Map<String, String>>(
      context,
      builder: (ctx) => AlbumEditorDialog(existingAlbum: existingAlbum),
    );
  }

  @override
  State<AlbumEditorDialog> createState() => _AlbumEditorDialogState();
}

class _AlbumEditorDialogState extends State<AlbumEditorDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  late bool _isHidden;
  String? _titleError;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.existingAlbum?.title ?? '',
    );
    _descController = TextEditingController(
      text: widget.existingAlbum?.description ?? '',
    );
    _isHidden = widget.existingAlbum?.hidden ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() {
        _titleError = AppStrings.albumTitleRequired;
      });
      return;
    }

    Navigator.of(context).pop({
      'title': title,
      'description': _descController.text.trim(),
      'hidden': _isHidden.toString(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isEditing = widget.existingAlbum != null;

    return AppDialog(
      title: isEditing ? AppStrings.editAlbum : AppStrings.newAlbum,
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _titleController,
              autofocus: true,
              style: TextStyle(
                fontSize: 14,
                color: AppPalette.textPrimary(isDark),
              ),
              decoration: InputDecoration(
                hintText: AppStrings.albumTitleHint,
                errorText: _titleError,
              ),
              onChanged: (_) {
                if (_titleError != null) {
                  setState(() => _titleError = null);
                }
              },
              onSubmitted: (_) => _handleSubmit(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descController,
              maxLines: 3,
              minLines: 2,
              style: TextStyle(
                fontSize: 14,
                color: AppPalette.textPrimary(isDark),
              ),
              decoration: InputDecoration(
                hintText: AppStrings.albumDescriptionHint,
              ),
            ),
            const SizedBox(height: 12),
            AppCheckRow(
              title: AppStrings.hideAlbumPrompt,
              icon: Icons.visibility_off_rounded,
              isChecked: _isHidden,
              filled: true,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _isHidden = !_isHidden);
              },
            ),
          ],
        ),
      ),
      actions: [
        AppButton.ghost(
          label: AppStrings.cancel,
          size: AppButtonSize.small,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton.primary(
          label: isEditing ? AppStrings.save : AppStrings.create,
          size: AppButtonSize.small,
          onPressed: _handleSubmit,
        ),
      ],
    );
  }
}
