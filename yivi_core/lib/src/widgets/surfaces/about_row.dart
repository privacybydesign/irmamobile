import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";

/// A fact about something, faint on the page without a card around it: the
/// label in grey at the start, the value at the end (About this card on a
/// card's details, and about the party on its page).
class AboutRow extends StatelessWidget {
  final String label;
  final String value;
  final Key? valueKey;

  const AboutRow({
    super.key,
    required this.label,
    required this.value,
    this.valueKey,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Padding(
      // In line with the text in the cards and the headings above.
      padding: const EdgeInsets.symmetric(
        horizontal: YiviSpace.x16,
        vertical: YiviSpace.x4,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: YiviSpace.x16,
        children: [
          Expanded(
            child: Text(
              label,
              style: palette.paragraphSmall.copyWith(
                color: palette.secondaryText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              key: valueKey,
              textAlign: TextAlign.right,
              style: palette.paragraphSmall.copyWith(color: palette.heading),
            ),
          ),
        ],
      ),
    );
  }
}
