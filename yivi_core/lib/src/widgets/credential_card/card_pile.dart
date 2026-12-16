import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../../models/credential.dart";
import "../flight/flight.dart";
import "card_art/credential_card_art.dart";

/// Up to four cards as a small fan, the first on top: the cards some values
/// come from ([CardPileRow]), or the cards of an activity entry at the start
/// of its row.
class CardPile extends StatelessWidget {
  final List<Credential> cards;

  /// How wide each card is drawn; the pile's box and the fan's offsets
  /// follow from it.
  final double cardWidth;

  /// The cards in grey (deleted).
  final bool greyedOut;

  /// Where each card is drawn, for flights from it ([FlightSpot]); none when
  /// null.
  final GlobalKey? Function(String hash)? keyOf;

  const CardPile({
    super.key,
    required this.cards,
    this.cardWidth = _baseWidth,
    this.greyedOut = false,
    this.keyOf,
  });

  static const int max = 4;
  static const double _baseWidth = 40;

  /// The pile's box for cards of [cardWidth].
  static Size sizeFor(double cardWidth) =>
      const Size(60, 38) * (cardWidth / _baseWidth);

  /// Where each of up to four cards lies at the base width: offset and turn
  /// (degrees).
  static const _fan = [
    (Offset(-7, 1), -9.0),
    (Offset(-1, 0), -2.0),
    (Offset(5, 1), 5.0),
    (Offset(10, 2), 11.0),
  ];

  @override
  Widget build(BuildContext context) {
    final scale = cardWidth / _baseWidth;
    final shown = cards.take(max).toList();
    final keyOf = this.keyOf;
    return SizedBox.fromSize(
      size: sizeFor(cardWidth),
      child: Stack(
        clipBehavior: Clip.none,
        // The first card on top, as in the done screen's stack the cards
        // fly into: none changes places.
        children: [
          for (final (i, card) in shown.indexed.toList().reversed)
            Positioned(
              left: (8 + _fan[i].$1.dx) * scale,
              top: (6 + _fan[i].$1.dy) * scale,
              child: Transform.rotate(
                angle: _fan[i].$2 * math.pi / 180,
                child: FlightSpot.maybe(
                  keyOf?.call(card.hash),
                  CredentialCardArt(
                    credential: card,
                    width: cardWidth,
                    greyedOut: greyedOut,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
