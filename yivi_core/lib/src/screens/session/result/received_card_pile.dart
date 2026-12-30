import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../util/angle.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/flight/flight.dart";

/// Several cards as a small, loose pile: each one slightly tilted and
/// nudged left or right, tucked under the one before. The last one, in
/// front, is as tall as its template; the ones under it have the shape of a
/// bank card, as in the stack of the Data tab. Used when an issuer
/// offers more than one card, so it is clear at a glance that these are
/// separate cards, while the values below stay the focus.
///
/// The tilt and offset depend only on a card's place in the pile, so the
/// pile looks the same every time (and in golden tests).
class ReceivedCardPile extends StatelessWidget {
  final List<Credential> cards;
  final double cardWidth;

  /// A key for the card at the same index, so it can fly elsewhere.
  final List<GlobalKey> cardKeys;

  const ReceivedCardPile({
    super.key,
    required this.cards,
    required this.cardWidth,
    required this.cardKeys,
  });

  /// How far each card sits below the one before, at most.
  static const double step = 26;

  /// How far each card of a pile of [count] sits below the one before:
  /// [step], less in a pile of more than four cards, which is as high as
  /// one of four.
  static double stepFor(int count) => count > 4 ? 3 * step / (count - 1) : step;

  /// Room above and below for the tilted corners.
  static const double margin = 12;

  static const _offsets = [-30.0, 26.0, -14.0, 32.0, -22.0, 18.0];
  static const _degrees = [-3.0, 2.5, -1.5, 3.0, -2.0, 1.5];

  /// The sideways nudge (in points) and tilt (in degrees) of card [index].
  static ({double dx, double degrees}) placementOf(int index) => (
    dx: _offsets[index % _offsets.length],
    degrees: _degrees[index % _degrees.length],
  );

  /// How card [i] shows when it is taller than a bank card.
  TallCard _tall(int i) =>
      i == cards.length - 1 ? TallCard.whole : TallCard.top;

  /// The height of the pile: down to its lowest card.
  double _height(BuildContext context) {
    final step = stepFor(cards.length);
    var lowest = 0.0;
    for (final (i, card) in cards.indexed) {
      lowest = math.max(
        lowest,
        i * step +
            CredentialCardArt.heightOf(
              context,
              card,
              cardWidth,
              tall: _tall(i),
            ),
      );
    }
    return lowest + 2 * margin;
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        key: const Key("card_pile"),
        height: _height(context),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final centre = (constraints.maxWidth - cardWidth) / 2;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                for (final (i, card) in cards.indexed)
                  Positioned(
                    left: centre + placementOf(i).dx,
                    top: margin + i * stepFor(cards.length),
                    child: Transform.rotate(
                      angle: radians(placementOf(i).degrees),
                      // A card a flight starts from hides while it flies.
                      child: FlightSpot.maybe(
                        i < cardKeys.length ? cardKeys[i] : null,
                        CredentialCardArt(
                          credential: card,
                          width: cardWidth,
                          tall: _tall(i),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
