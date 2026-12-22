import "package:material_ui/material_ui.dart";

import "../../theme/yivi_space.dart";
import "../credential_card/attribute_groups/attribute_value_formatting.dart";

/// A fact as a value in a card's details: its label over its value, 8 above
/// and below, at least 44 high, no line between two of them. The rows of
/// the technical details, of a card and of a request. What holds them has
/// no room of its own above and below.
class FactRow extends StatelessWidget {
  final String label;
  final String value;
  final Key? valueKey;

  /// Whether the value can be selected, to copy it (an identifier).
  final bool selectable;

  const FactRow({
    super.key,
    required this.label,
    required this.value,
    this.valueKey,
    this.selectable = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = attributeValueStyle(
      context,
      AttributeColors.of(context).value,
    );
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: YiviSpace.minTap),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: YiviSpace.x8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: YiviSpace.x2,
            children: [
              Text(label, style: attributeLabelStyle(context)),
              if (selectable)
                SelectableText(value, key: valueKey, style: style)
              else
                Text(value, key: valueKey, style: style),
            ],
          ),
        ),
      ),
    );
  }
}
