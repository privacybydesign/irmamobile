import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";

/// The header above a group of rows or cards: the palette's section header
/// (in sentence case), 24 above it and
/// [below] under it, [inset] in from the group's side, or [padding] where
/// the page sets its own room. A [hint] (grey, small) can stand at its
/// end, such as "Pick several". The one section heading of the app: the
/// text is shown as written (the translations are in sentence case).
class SectionHeader extends StatelessWidget {
  final String text;
  final String? hint;
  final double inset;
  final double below;

  /// Instead of [inset], [below] and the 24 above.
  final EdgeInsetsGeometry? padding;

  const SectionHeader(
    this.text, {
    super.key,
    this.hint,
    this.inset = YiviSpace.x4,
    this.below = YiviSpace.x8,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final title = Semantics(
      header: true,
      child: Text(text, style: palette.sectionHeader),
    );
    final hint = this.hint;
    return Padding(
      padding:
          padding ?? EdgeInsets.fromLTRB(inset, YiviSpace.x24, inset, below),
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
