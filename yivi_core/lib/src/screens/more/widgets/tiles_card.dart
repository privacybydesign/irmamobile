import "package:material_ui/material_ui.dart";

import "../../../widgets/surfaces/inset_group.dart";
import "../../../widgets/surfaces/list_row.dart";

/// A rounded group of [Tile]s with dividers between them; the dividers start
/// after the tiles' icon squares.
class TilesCard extends StatelessWidget {
  final List<Widget> children;

  const TilesCard({required this.children});

  @override
  Widget build(BuildContext context) =>
      InsetGroup(dividerIndent: ListRow.iconRowIndent, children: children);
}
