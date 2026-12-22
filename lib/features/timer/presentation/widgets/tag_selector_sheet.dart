import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/section_header.dart';
import '../../data/tag_repository.dart';
import '../../domain/timer_models.dart';
import '../timer_controller.dart';

/// Pill showing the active tag; opens the tag sheet.
class TagSelectorPill extends StatelessWidget {
  const TagSelectorPill({super.key, required this.tag, required this.onTap});

  final WorkTag? tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final tag = this.tag;
    return Semantics(
      button: true,
      label: 'Tag: ${tag?.name ?? 'None'}. Change tag',
      excludeSemantics: true,
      child: Material(
        color: colors.bgSurface,
        shape: StadiumBorder(side: BorderSide(color: colors.borderSubtle)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppTheme.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (tag != null) ...[
                    TagDot(color: colors.tag(tag.colorHex)),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      tag?.name ?? 'No tag',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.labelPill,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.expand_more,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TagDot extends StatelessWidget {
  const TagDot({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 8,
    height: 8,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

Future<void> showTagSelectorSheet(
  BuildContext context,
  TimerController controller,
) async {
  // The sheet pops with true to ask for the manage sheet, which opens from
  // here because the first sheet's own context is gone by then.
  final manage = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _TagSelectorSheet(controller: controller),
  );
  if ((manage ?? false) && context.mounted) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _ManageTagsSheet(controller: controller),
    );
  }
}

class _TagSelectorSheet extends StatelessWidget {
  const _TagSelectorSheet({required this.controller});

  final TimerController controller;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 8),
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppTheme.screenPadding,
                  0,
                  AppTheme.screenPadding,
                  8,
                ),
                child: Text('TAG', style: type.headingSection),
              ),
              _SheetRow(
                leading: Icon(
                  Icons.label_off_outlined,
                  size: 20,
                  color: colors.textSecondary,
                ),
                label: 'No tag',
                selected: controller.state.activeTagId == null,
                onTap: () {
                  controller.selectTag(null);
                  Navigator.of(context).pop();
                },
              ),
              for (final tag in controller.tags)
                _SheetRow(
                  leading: TagDot(color: colors.tag(tag.colorHex)),
                  label: tag.name,
                  selected: tag.id == controller.state.activeTagId,
                  onTap: () {
                    controller.selectTag(tag.id);
                    Navigator.of(context).pop();
                  },
                ),
              _SheetRow(
                leading: Icon(Icons.add, size: 20, color: colors.textSecondary),
                label: 'New Tag',
                selected: false,
                onTap: () async {
                  final created = await showDialog<WorkTag>(
                    context: context,
                    builder: (_) => _TagDialog(controller: controller),
                  );
                  if (created != null && context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
              ),
              _SheetRow(
                leading: Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: colors.textSecondary,
                ),
                label: 'Manage Tags',
                selected: false,
                onTap: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.leading,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Widget leading;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.screenPadding,
            ),
            child: Row(
              children: [
                SizedBox(width: 20, child: Center(child: leading)),
                const SizedBox(width: 16),
                Expanded(child: Text(label, style: type.bodyPrimary)),
                if (selected) Icon(Icons.check, color: colors.textPrimary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rename and recolour sheet: one row per tag with edit and delete.
class _ManageTagsSheet extends StatelessWidget {
  const _ManageTagsSheet({required this.controller});

  final TimerController controller;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 8),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppTheme.screenPadding,
                  0,
                  AppTheme.screenPadding,
                  0,
                ),
                child: SectionHeader('MANAGE TAGS'),
              ),
              for (final tag in controller.tags)
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: AppTheme.screenPadding,
                      right: 8,
                    ),
                    child: Row(
                      children: [
                        TagDot(color: colors.tag(tag.colorHex)),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(tag.name, style: type.bodyPrimary),
                        ),
                        IconButton(
                          onPressed: () => showDialog<WorkTag>(
                            context: context,
                            builder: (_) =>
                                _TagDialog(controller: controller, tag: tag),
                          ),
                          tooltip: 'Edit ${tag.name}',
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          color: colors.textSecondary,
                        ),
                        IconButton(
                          onPressed: () => _confirmDelete(context, tag),
                          tooltip: 'Delete ${tag.name}',
                          icon: const Icon(Icons.delete_outline, size: 20),
                          color: colors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WorkTag tag) async {
    final colors = AppColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete tag "${tag.name}"?'),
        content: const Text(
          'Sessions logged with it stay in your history as "No tag".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(foregroundColor: colors.textSecondary),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: colors.statusDanger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await controller.deleteTag(tag.id);
  }
}

/// Creates a tag, or edits [tag] when given.
class _TagDialog extends StatefulWidget {
  const _TagDialog({required this.controller, this.tag});

  final TimerController controller;
  final WorkTag? tag;

  @override
  State<_TagDialog> createState() => _TagDialogState();
}

class _TagDialogState extends State<_TagDialog> {
  static const _maxLength = 24;
  static const _palette = [
    0xFFF4F4F5,
    0xFF38BDF8,
    0xFFA78BFA,
    0xFF34D399,
    0xFFFBBF24,
    0xFFF87171,
  ];
  static const _paletteNames = [
    'Neutral',
    'Blue',
    'Violet',
    'Green',
    'Amber',
    'Red',
  ];

  late final _nameController = TextEditingController(text: widget.tag?.name);
  late int _colorHex = widget.tag?.colorHex ?? _palette[1];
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
              for (var i = 0; i < _palette.length; i++)
                _ColorSwatch(
                  colorHex: _palette[i],
                  name: _paletteNames[i],
                  selected: _palette[i] == _colorHex,
                  onTap: () => setState(() => _colorHex = _palette[i]),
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
