import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";

/// A party as a row: something of theirs at the start ([lead]: the logo,
/// or the cards of an activity with the logo on their corner), the name,
/// and one line under it. The one look of a row about a party: a row of
/// the Activity tab, a row of a card's activity, and the card that says
/// who issues or asks ([RequestorCard]).
///
/// It draws no ground, takes no taps and says nothing to a screen reader:
/// what holds it does (a white band, a card, a button).
class PartyRow extends StatelessWidget {
  final Widget lead;
  final String title;
  final Key? titleKey;

  /// A name that says who the page is about may wrap; a row of a list
  /// keeps to one line.
  final int titleMaxLines;

  /// At the end of the title's line, grey: when it happened.
  final String? time;

  /// Under the title: what happened, or who vouches; see [secondStyle].
  final Widget? second;

  /// A chevron at the end: among rows that only show something, this one
  /// opens.
  final bool chevron;
  final Key? chevronKey;
  final double minHeight;

  /// Above and below the row, between [lead] and the text, and between
  /// the title and [second]: a list with long names and a lot of rows
  /// (the Activity tab) takes more room than a row on a card.
  final double verticalPadding;
  final double leadGap;
  final double lineGap;

  const PartyRow({
    super.key,
    required this.lead,
    required this.title,
    this.titleKey,
    this.titleMaxLines = 1,
    this.time,
    this.second,
    this.chevron = false,
    this.chevronKey,
    this.minHeight = 0,
    this.verticalPadding = YiviSpace.x12,
    this.leadGap = gap,
    this.lineGap = YiviSpace.x2,
  });

  /// The logo at the start of a row that has no cards to show.
  static const double logoSize = 44;

  /// Between [lead] and the text.
  static const double gap = YiviSpace.x12;

  /// The line under the title, in grey unless [color] says more (who
  /// vouches, in its colour).
  static TextStyle secondStyle(YiviPalette palette, {Color? color}) =>
      palette.paragraphSmall.copyWith(color: color ?? palette.heading);

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final time = this.time;
    final name = Text(
      title,
      key: titleKey,
      maxLines: titleMaxLines,
      overflow: TextOverflow.ellipsis,
      style: palette
          .display(16, weight: FontWeight.w500)
          .copyWith(color: palette.text),
    );
    return Stack(
      children: [
        Container(
          constraints: BoxConstraints(minHeight: minHeight),
          alignment: AlignmentDirectional.centerStart,
          padding: EdgeInsetsDirectional.fromSTEB(
            YiviSpace.x16,
            verticalPadding,
            chevron ? 40 : YiviSpace.x16,
            verticalPadding,
          ),
          child: Row(
            spacing: leadGap,
            children: [
              lead,
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: lineGap,
                  children: [
                    if (time == null)
                      name
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        spacing: YiviSpace.x8,
                        children: [
                          Expanded(child: name),
                          Text(
                            time,
                            style: palette.rowSubtitle.copyWith(
                              color: palette.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ?second,
                  ],
                ),
              ),
            ],
          ),
        ),
        if (chevron)
          PositionedDirectional(
            end: 12,
            top: 0,
            bottom: 0,
            child: Center(
              child: Icon(
                Icons.chevron_right_rounded,
                key: chevronKey,
                size: 22,
                color: palette.faint,
              ),
            ),
          ),
      ],
    );
  }
}
