import "package:material_ui/material_ui.dart";

import "../../../theme/theme.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../widgets/text/translated_text.dart";

/// A row that is swiped to the left to delete it: behind it, from edge to
/// edge, red with a bin and "Delete" at the end.
class YiviDismissible extends StatelessWidget {
  final Widget child;
  final VoidCallback onDismissed;

  const YiviDismissible({
    required super.key,
    required this.child,
    required this.onDismissed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = YiviTheme.of(context);

    final background = Container(
      color: YiviPalette.of(context).dangerFill,
      padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
      alignment: AlignmentDirectional.centerEnd,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: YiviSpace.x4,
        children: [
          const Icon(
            Icons.delete_outline_rounded,
            size: 22,
            color: Colors.white,
          ),
          TranslatedText(
            "ui.delete",
            style: theme.textTheme.bodyMedium!.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );

    return Dismissible(
      key: super.key!,
      onDismissed: (_) => onDismissed(),
      direction: DismissDirection.endToStart,
      background: background,
      child: child,
    );
  }
}
