import "package:flutter/widgets.dart";

import "../../../widgets/flight/flight.dart";

/// A card that flies to its place in a result page's pile: from where it was
/// ([from], its box unturned, with [fromTurn]) to [to] with [toTurn]. [key]
/// marks that place, [z] is how high it lies in the pile, and [hide] are the
/// places hidden while it flies. Without a [toTurn] its place is not on
/// screen, and it does not fly.
typedef LandingCard = ({
  GlobalKey key,
  Rect from,
  double fromTurn,
  FlightTarget to,
  double? toTurn,
  int z,
  List<GlobalKey> hide,
  Widget Function(Size size) picture,
});

/// Flies [cards] into the pile of a result page, the bottom card first, so
/// each lands on top of the one before: the first after [wait], each next one
/// [stagger] later, [duration] each. Returns the places that a card flies to.
Set<GlobalKey> landCards(
  BuildContext context,
  List<LandingCard> cards, {
  required Duration duration,
  required Duration wait,
  required Duration stagger,
}) {
  final flying = <GlobalKey>{};
  final order = [...cards]..sort((a, b) => a.z.compareTo(b.z));
  for (final (n, card) in order.indexed) {
    final toTurn = card.toTurn;
    if (toTurn == null) continue;
    final flies = Flight.start(
      context,
      fromRect: card.from,
      to: card.to,
      keys: [
        FlightKey(0, FlightKey.start, turn: card.fromTurn),
        FlightKey(1, FlightKey.end, turn: toTurn),
      ],
      duration: duration,
      delay: wait + stagger * n,
      hide: card.hide,
      z: 8 + card.z,
      // At the frame's size: a card of another shape is not stretched.
      copy: (context, frame) => card.picture(frame.size),
    );
    if (flies) flying.add(card.key);
  }
  return flying;
}
