import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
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
    final tag = this.tag;
    return Semantics(
      button: true,
      label: 'Tag: ${tag?.name ?? 'None'}. Change tag',
      excludeSemantics: true,
      child: Material(
        color: AppColors.bgSurface,
        shape: const StadiumBorder(
          side: BorderSide(color: AppColors.borderSubtle),
        ),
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
                    TagDot(color: Color(tag.colorHex)),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      tag?.name ?? 'No tag',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelPill,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.expand_more,
                    size: 18,
                    color: AppColors.textSecondary,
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
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _TagSelectorSheet(controller: controller),
  );
}

class _TagSelectorSheet extends StatelessWidget {
  const _TagSelectorSheet({required this.controller});

  final TimerController controller;

  @override
  Widget build(BuildContext context) {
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
                  8,
                ),
                child: Text('TAG', style: AppTypography.headingSection),
              ),
              for (final tag in controller.tags)
                _SheetRow(
                  leading: TagDot(color: Color(tag.colorHex)),
                  label: tag.name,
                  selected: tag.id == controller.state.activeTagId,
                  onTap: () {
                    controller.selectTag(tag.id);
                    Navigator.of(context).pop();
                  },
                ),
              _SheetRow(
                leading: const Icon(
                  Icons.add,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
                label: 'New Tag',
                selected: false,
                onTap: () async {
                  final created = await showDialog<WorkTag>(
                    context: context,
                    builder: (_) => _NewTagDialog(controller: controller),
                  );
                  if (created != null && context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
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
                Expanded(child: Text(label, style: AppTypography.bodyPrimary)),
                if (selected)
                  const Icon(Icons.check, color: AppColors.textPrimary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NewTagDialog extends StatefulWidget {
  const _NewTagDialog({required this.controller});

  final TimerController controller;

  @override
  State<_NewTagDialog> createState() => _NewTagDialogState();
}

class _NewTagDialogState extends State<_NewTagDialog> {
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
    'White',
    'Blue',
    'Violet',
    'Green',
    'Amber',
    'Red',
  ];

  final _nameController = TextEditingController();
  int _colorHex = _palette[1];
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
      final tag = await widget.controller.createTag(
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
    return AlertDialog(
      title: const Text('New Tag'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            maxLength: _maxLength,
            textCapitalization: TextCapitalization.sentences,
            style: AppTypography.bodyPrimary,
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
          style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _saving ? null : _save,
          style: TextButton.styleFrom(foregroundColor: AppColors.textPrimary),
          child: const Text('Create'),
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
                color: Color(colorHex),
                shape: BoxShape.circle,
                border: selected
                    ? Border.all(color: AppColors.textPrimary, width: 2)
                    : null,
              ),
              child: selected
                  ? const Icon(
                      Icons.check,
                      size: 16,
                      color: AppColors.accentFocusOnFill,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
