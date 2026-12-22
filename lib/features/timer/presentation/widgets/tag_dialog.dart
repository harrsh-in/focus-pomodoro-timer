import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/tag_palette.dart';
import '../../data/tag_repository.dart';
import '../../domain/timer_models.dart';
import '../timer_controller.dart';

/// Creates a tag, or edits [tag] when given. Pops with the saved tag.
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
  bool _saving = false;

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
    setState(() => _saving = true);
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
          _saving = false;
          _error = 'A tag with this name already exists';
        });
      }
    } catch (_) {
      // Keep the dialog usable, but let the error surface.
      if (mounted) setState(() => _saving = false);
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
                _ColorSwatch(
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
          onPressed: _saving ? null : _save,
          style: TextButton.styleFrom(foregroundColor: colors.textPrimary),
          child: Text(widget.tag == null ? 'Create' : 'Save'),
        ),
      ],
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.colorHex,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final int colorHex;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final fill = colors.tag(colorHex);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox.square(
          dimension: AppTheme.minTouchTarget,
          child: Center(
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: selected
                    ? Border.all(color: colors.textPrimary, width: 2)
                    : null,
              ),
              child: selected
                  ? Icon(
                      Icons.check,
                      size: 16,
                      // Swatches range from light to dark; pick a readable check.
                      color:
                          ThemeData.estimateBrightnessForColor(fill) ==
                              Brightness.dark
                          ? Colors.white
                          : Colors.black,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
