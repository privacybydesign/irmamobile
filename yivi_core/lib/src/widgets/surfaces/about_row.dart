import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "list_row.dart";

/// A fact about something as a row of a table in a card: the label at the
/// start, its value in grey at the end (About this card on a card's
/// details, about the party on its page). As high as a dense list row, so
/// it sits in one card with rows that go somewhere.
class AboutRow extends StatelessWidget {
  final String label;
  final String value;
  final Key? valueKey;

  /// A button about the value, just before it (the "i" of the share count).
  final Widget? info;

  const AboutRow({
    super.key,
    required this.label,
    required this.value,
    this.valueKey,
    this.info,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final style = palette.rowTitle;
    Widget text(String text, {Key? key, Color? color, TextAlign? align}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: YiviSpace.x12),
          child: Text(
            text,
            key: key,
            textAlign: align,
            style: style.copyWith(color: color),
          ),
        );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: ListRow.heightDense),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x16),
        // The label as wide as its words, at most half the row; the value
        // at the end of the rest. Both wrap when longer (large text).
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              // Read as one: the label, then its value.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
                child: Semantics(
                  label: "$label, $value",
                  child: ExcludeSemantics(
                    child: text(label, color: palette.text),
                  ),
                ),
              ),
              const SizedBox(width: YiviSpace.x12),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ?info,
                    Flexible(
                      child: ExcludeSemantics(
                        child: text(
                          value,
                          key: valueKey,
                          color: palette.secondaryText,
                          align: TextAlign.end,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
