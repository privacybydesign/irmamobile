import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";

/// The look of a band of rows from edge to edge: the surface colour, with a
/// hairline above and below it in light mode.
BoxDecoration bandDecoration(YiviPalette palette) => BoxDecoration(
  color: palette.surface,
  border: palette.isDark
      ? null
      : Border.symmetric(horizontal: BorderSide(color: palette.divider)),
);

/// The header above a band: a day of the Activity tab, "New" and "Earlier"
/// on the Notifications tab. [top] is the room above it.
class BandHeader extends StatelessWidget {
  final String text;
  final double top;
  final TextOverflow? overflow;

  const BandHeader(
    this.text, {
    super.key,
    this.top = YiviSpace.x16,
    this.overflow,
  });

  /// Between the header and the band.
  static const double below = 10;

  /// How high one line of it is, before the user's text size.
  static const double lineHeight = 24;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(YiviSpace.x16, top, YiviSpace.x16, below),
    child: Semantics(
      header: true,
      container: true,
      child: Text(
        text,
        maxLines: 1,
        overflow: overflow,
        style: YiviPalette.of(
          context,
        ).display(18).copyWith(height: lineHeight / 18),
      ),
    ),
  );
}
