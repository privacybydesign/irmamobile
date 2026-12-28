import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../../models/credential.dart";
import "../flight/flight.dart";
import "card_art/credential_card_art.dart";

/// Up to four cards as a small fan around the middle of its box, the first
/// on top: the cards some values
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

  /// Where the cards lie at the base width, by how many there are: offset
  /// from the middle of the box and turn (degrees), the top card first. One
  /// card lies straight; more fan out evenly around the middle.
  static const _fans = [
    [(Offset(0, 0), 0.0)],
    [(Offset(-4, 0), -6.0), (Offset(4, 1), 6.0)],
    [(Offset(-6, 1), -9.0), (Offset(0, 0), 0.0), (Offset(6, 1), 9.0)],
    [
      (Offset(-8, 1), -9.0),
      (Offset(-2, 0), -2.0),
      (Offset(4, 1), 5.0),
      (Offset(9, 2), 11.0),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final scale = cardWidth / _baseWidth;
    final shown = cards.take(max).toList();
    if (shown.isEmpty) return SizedBox.fromSize(size: sizeFor(cardWidth));
    final fan = _fans[shown.length - 1];
    final box = sizeFor(cardWidth);
    final card = Size(cardWidth, cardWidth / CredentialCardArt.aspectRatio);
    final keyOf = this.keyOf;
    return SizedBox.fromSize(
      size: box,
      child: Stack(
        clipBehavior: Clip.none,
        // The first card on top, as in the done screen's stack the cards
        // fly into: none changes places.
        children: [
          for (final (i, credential) in shown.indexed.toList().reversed)
            Positioned(
              left: (box.width - card.width) / 2 + fan[i].$1.dx * scale,
              top: (box.height - card.height) / 2 + fan[i].$1.dy * scale,
              child: Transform.rotate(
                angle: fan[i].$2 * math.pi / 180,
                child: FlightSpot.maybe(
                  keyOf?.call(credential.hash),
                  CredentialCardArt(
                    credential: credential,
                    width: cardWidth,
                    greyedOut: greyedOut,
                    // Cards that overlap: the top of a taller one.
                    tall: TallCard.top,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
