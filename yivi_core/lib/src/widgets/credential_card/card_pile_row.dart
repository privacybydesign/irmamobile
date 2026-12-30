import "package:material_ui/material_ui.dart";

import "../../models/credential.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "card_pile.dart";

/// "Uit 2 kaartjes in je app · Wijzig ›": the cards some values come from,
/// fanned, a line saying so, and one blue action ([action], [onTap]). On the
/// share screen's overview and on a shared entry's activity details.
class CardPileRow extends StatelessWidget {
  final List<Credential> cards;

  /// Where each card is drawn, for flights from it ([FlightSpot]); none when
  /// null.
  final GlobalKey? Function(String hash)? keyOf;
  final String text;
  final String action;
  final VoidCallback? onTap;

  /// On the row's tap target, and on the action.
  final Key? tapKey;
  final Key? actionKey;

  const CardPileRow({
    super.key,
    required this.cards,
    required this.text,
    required this.action,
    required this.onTap,
    this.keyOf,
    this.tapKey,
    this.actionKey,
  });

  /// From how many times the normal text size the action goes under the
  /// words.
  static const _stackedFrom = 1.6;

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final keyOf = this.keyOf;
    final words = Text(text, style: palette.paragraphSmallSnug);
    final change = Row(
      key: actionKey,
      mainAxisSize: MainAxisSize.min,
      // The chevron belongs to the word: 6 behind it, with the 2.7 that is
      // left of the glyph's own empty side.
      spacing: 3.3,
      children: [
        Flexible(
          child: Text(
            action,
            style: palette
                .body(15, weight: FontWeight.w600)
                .copyWith(color: palette.link),
          ),
        ),
        // The glyph has a third of its box empty at each side: the box is
        // cut at the left, so little of it is left.
        SizedBox(
          width: 13,
          height: 18,
          child: OverflowBox(
            minWidth: 18,
            maxWidth: 18,
            alignment: Alignment.centerRight,
            child: Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: palette.link,
            ),
          ),
        ),
      ],
    );
    // With large text the action goes under the words, not beside them.
    final stacked =
        MediaQuery.textScalerOf(context).scale(14) / 14 > _stackedFrom;
    return Semantics(
      button: onTap != null,
      label: onTap == null ? text : "$text, $action",
      excludeSemantics: true,
      container: true,
      onTap: onTap,
      child: GestureDetector(
        key: tapKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              10,
              14,
              YiviSpace.x4,
              YiviSpace.x8,
            ),
            child: Row(
              spacing: YiviSpace.x12,
              children: [
                CardPile(cards: cards, keyOf: keyOf),
                if (stacked)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: YiviSpace.x4,
                      children: [words, if (onTap != null) change],
                    ),
                  )
                else ...[
                  Expanded(child: words),
                  // Nothing to do: no link.
                  if (onTap != null) change,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
