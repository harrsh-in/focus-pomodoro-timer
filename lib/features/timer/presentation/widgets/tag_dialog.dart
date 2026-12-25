import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/timer_models.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/tag_palette.dart';
import '../../data/tag_repository.dart';
import '../timer_controller.dart';
import 'tag_color_button.dart';

// Creates a tag, or edits [tag] when given. Pops with the saved tag.
class TagDialog extends StatefulWidget {
  const TagDialog({super.key, required this.controller, this.tag});

  final TimerController controller;
  final WorkTag? tag;

  @override
  State<TagDialog> createState() => _TagDialogState();
}

class _TagDialogState extends State<TagDialog> {
  static const _maxLength = 24;

  late final _nameController = TextEditingController(text: widget.tag?.name);
  late int _colorHex = widget.tag?.colorHex ?? TagPalette.blue;
  String? _error;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a name');
      return;
    }
    setState(() => _isSaving = true);
    try {
      final existing = widget.tag;
      final tag = existing == null
          ? await widget.controller.createTag(name: name, colorHex: _colorHex)
          : await widget.controller.updateTag(
              existing.id,
              name: name,
              colorHex: _colorHex,
            );
      if (mounted) Navigator.of(context).pop(tag);
    } on DuplicateTagNameException {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = 'A tag with this name already exists';
        });
      }
    } catch (_) {
      // Keep the dialog usable, but let the error surface.
      if (mounted) setState(() => _isSaving = false);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return AlertDialog(
      title: Text(widget.tag == null ? 'New Tag' : 'Edit Tag'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            maxLength: _maxLength,
            textCapitalization: TextCapitalization.sentences,
            style: type.bodyPrimary,
            decoration: InputDecoration(
              hintText: 'Tag name',
              errorText: _error,
              counterText: '',
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (:hex, :name) in TagPalette.choices)
                TagColorButton(
                  colorHex: hex,
                  name: name,
                  selected: hex == _colorHex,
                  onTap: () => setState(() => _colorHex = hex),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: colors.textSecondary),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _isSaving ? null : _save,
          style: TextButton.styleFrom(foregroundColor: colors.textPrimary),
          child: Text(widget.tag == null ? 'Create' : 'Save'),
        ),
      ],
    );
  }
}
