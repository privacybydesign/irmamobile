import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/adaptive_layout.dart";
import "party_row.dart";
import "row_highlight.dart";

/// A [PartyRow] as a row of a list that opens: it lights up grey under the
/// finger, the lines next to it giving way ([RowHighlight]), with a line
/// under it from the text to the edge ([divider]). What holds it gives the
/// fill and says what it is to a screen reader.
///
/// A row of the Activity or Notifications tab is [roomy]: they are many,
/// and long names. A row on a card is closer.
class PartyListRow extends StatelessWidget {
  final Widget lead;

  /// The width of [lead]: the divider starts under the text.
  final double leadWidth;
  final String title;
  final String time;
  final Widget second;
  final bool chevron;
  final bool divider;
  final bool roomy;
  final VoidCallback onTap;

  const PartyListRow({
    super.key,
    required this.lead,
    required this.leadWidth,
    required this.title,
    required this.time,
    required this.second,
    required this.chevron,
    required this.divider,
    this.roomy = true,
    required this.onTap,
  });

  /// Between [lead] and the text of a [roomy] row.
  static const double _roomyLeadGap = 14;

  @override
  Widget build(BuildContext context) {
    final leadGap = roomy ? _roomyLeadGap : PartyRow.gap;
    return RowPress(
      onTap: onTap,
      onHighlightChanged: RowHighlight.of(context),
      child: Stack(
        children: [
          PartyRow(
            chevron: chevron,
            time: time,
            // A roomy row is 76 high; on a tablet, with more room, 88.
            verticalPadding: !roomy
                ? YiviSpace.x12
                : isTabletWindow(context)
                ? 24
                : 18,
            leadGap: leadGap,
            lineGap: roomy ? 5 : YiviSpace.x2,
            lead: ExcludeSemantics(child: lead),
            title: title,
            second: second,
          ),
          if (divider)
            PositionedDirectional(
              start: YiviSpace.x16 + leadWidth + leadGap,
              end: 0,
              bottom: 0,
              child: RowLine.below(
                child: Divider(
                  height: 1,
                  color: YiviPalette.of(context).divider,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
