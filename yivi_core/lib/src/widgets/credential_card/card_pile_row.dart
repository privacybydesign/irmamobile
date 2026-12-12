import "package:material_ui/material_ui.dart";

import "../../models/credential.dart";
import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../flight/flight.dart";
import "card_art/credential_card_art.dart";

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

  /// Where each of up to four cards lies: offset and turn (degrees).
  static const _fan = [
    (Offset(-7, 1), -9.0),
    (Offset(-1, 0), -2.0),
    (Offset(5, 1), 5.0),
    (Offset(10, 2), 11.0),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final shown = cards.take(4).toList();
    final keyOf = this.keyOf;
    final words = Text(
      text,
      style: palette.paragraphSmall.copyWith(
        height: 20 / 14,
        color: palette.text,
      ),
    );
    final change = Row(
      key: actionKey,
      mainAxisSize: MainAxisSize.min,
      spacing: 7,
      children: [
        Flexible(
          child: Text(
            action,
            style: palette
                .body(15, weight: FontWeight.w600)
                .copyWith(color: palette.link),
          ),
        ),
        Icon(Icons.chevron_right_rounded, size: 18, color: palette.link),
      ],
    );
    // With large text the action goes under the words, not beside them.
    final stacked = MediaQuery.textScalerOf(context).scale(14) / 14 > 1.6;
    return Semantics(
      button: onTap != null,
      label: onTap == null ? text : "$text, $action",
      excludeSemantics: true,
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
                SizedBox(
                  width: 60,
                  height: 38,
                  child: Stack(
                    clipBehavior: Clip.none,
                    // The first card on top, as in the done screen's
                    // stack the cards fly into: none changes places.
                    children: [
                      for (final (i, card) in shown.indexed.toList().reversed)
                        Positioned(
                          left: 8 + _fan[i].$1.dx,
                          top: 6 + _fan[i].$1.dy,
                          child: Transform.rotate(
                            angle: _fan[i].$2 * 3.14159265 / 180,
                            child: FlightSpot.maybe(
                              keyOf?.call(card.hash),
                              CredentialCardArt(credential: card, width: 40),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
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
