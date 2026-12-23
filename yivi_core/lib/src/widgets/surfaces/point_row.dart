import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/adaptive_layout.dart";
import "icon_square.dart";

/// A point of a short explanation, as a row of a group: an icon square, a
/// bold line and a line under it (the enrollment pages, and why a card can
/// be shared a number of times).
class PointRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;

  /// Above and below the row's content: more on the enrollment's tablet
  /// pages, which have the room.
  final double vertical;

  const PointRow({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.vertical = YiviSpace.x12,
  });

  /// The icon square's size.
  static const double _iconSize = 40;

  /// Where the text starts: the divider indent of a group of these rows.
  static const double dividerIndent = YiviSpace.x16 + _iconSize + YiviSpace.x12;

  /// The icon square in front, also of the terms' document rows.
  static Widget iconSquare(YiviPalette palette, IconData icon) => IconSquare(
    icon: icon,
    fill: palette.tint,
    ink: palette.link,
    size: _iconSize,
    iconSize: 22,
    radius: 10,
  );

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final tablet = isTabletWindow(context);
    return MergeSemantics(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: YiviSpace.x16,
          vertical: vertical,
        ),
        child: Row(
          spacing: YiviSpace.x12,
          children: [
            ExcludeSemantics(child: iconSquare(palette, icon)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: palette
                        .body(tablet ? 16 : 15, weight: FontWeight.w700)
                        .copyWith(color: palette.heading),
                  ),
                  Text(
                    text,
                    style: palette
                        .body(tablet ? 14.5 : 13.5)
                        .copyWith(color: palette.secondaryText),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
