import "package:collection/collection.dart";
import "package:material_ui/material_ui.dart";

import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../widgets/surfaces/inset_group.dart";
import "tiles.dart";

class RadioTilesCard extends StatefulWidget {
  /// The options' labels, in the user's language.
  final List<String> options;

  final Function(int index) onChanged;
  final int? defaultSelectedIndex;

  /// A heading above the group.
  final String? header;

  const RadioTilesCard({
    super.key,
    this.header,
    required this.options,
    required this.onChanged,
    this.defaultSelectedIndex,
  });

  @override
  State<RadioTilesCard> createState() => _RadioTilesCardState();
}

class _RadioTilesCardState extends State<RadioTilesCard> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    if (widget.defaultSelectedIndex != null) {
      _selectedIndex = widget.defaultSelectedIndex!;
    }
  }

  void _onChangeOptions(int index) {
    setState(() => _selectedIndex = index);
    widget.onChanged(_selectedIndex);
  }

  @override
  Widget build(BuildContext context) {
    final check = YiviPalette.of(context).successInk;
    return InsetGroup(
      header: widget.header,
      children: widget.options
          .mapIndexed(
            // One stop that says which option it is and whether it is the
            // chosen one: a radio button.
            (i, option) => Semantics(
              container: true,
              label: option,
              checked: i == _selectedIndex,
              inMutuallyExclusiveGroup: true,
              onTap: () => _onChangeOptions(i),
              excludeSemantics: true,
              child: Tile(
                isLink: false,
                label: option,
                onTap: () => _onChangeOptions(i),
                trailing: i == _selectedIndex
                    ? Icon(Icons.check_rounded, color: check)
                    : const SizedBox(width: YiviSpace.x24),
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}
