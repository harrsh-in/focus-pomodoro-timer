import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'section_header.dart';

/// Opens [builder]'s widget as a scroll-controlled modal bottom sheet.
Future<T?> showListSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      builder: builder,
    );

/// Body of a bottom sheet: a heading and rows that scroll on short phones,
/// up to 70% of the screen height. Rebuilds when [listenable] changes.
class ListSheet extends StatelessWidget {
  const ListSheet({
    super.key,
    required this.title,
    required this.listenable,
    required this.rows,
  });

  final String title;
  final Listenable listenable;

  /// The rows below the heading.
  final List<Widget> Function(BuildContext context) rows;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      ),
      child: ListenableBuilder(
        listenable: listenable,
        builder: (context, _) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 8),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.screenPadding,
              ),
              child: SectionHeader(title),
            ),
            ...rows(context),
          ],
        ),
      ),
    ),
  );
}
