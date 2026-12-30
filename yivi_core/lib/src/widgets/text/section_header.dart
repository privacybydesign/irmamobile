import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../surfaces/list_row.dart";

/// The header above a group of rows or cards: the palette's section header
/// (in sentence case, quiet grey), [top] above it and [below] under it, so
/// it sits close to its own group. [inset] in from the group's side: by
/// default where the text in the group's rows starts ([ListRow.side]; for
/// rows with an icon in front, where the icon starts). A [hint] (grey,
/// small) can stand at its end, such as "Pick several". The one section
/// heading of the app: the text is shown as written (the translations are
/// in sentence case).
class SectionHeader extends StatelessWidget {
  final String text;
  final String? hint;
  final double inset;
  final double top;
  final double below;

  /// The usual room under a header.
  static const double defaultBelow = 6;

  const SectionHeader(
    this.text, {
    super.key,
    this.hint,
    this.inset = ListRow.side,
    this.top = YiviSpace.x32,
    this.below = defaultBelow,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final title = Semantics(
      header: true,
      container: true,
      child: Text(text, style: palette.sectionHeader),
    );
    final hint = this.hint;
    return Padding(
      padding: EdgeInsets.fromLTRB(inset, top, inset, below),
      child: hint == null
          ? title
          : Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: title),
                Text(
                  hint,
                  style: palette.rowSubtitle.copyWith(
                    color: palette.secondaryText,
                  ),
                ),
              ],
            ),
    );
  }
}
