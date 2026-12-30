import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../../../util/laid_out_box.dart";
import "../../../widgets/flight/flight.dart";
import "card_landing.dart";

/// The flight of the offered cards into "Success": when the user adds the
/// cards, [capture] notes where each card of the fan is and how it lies; on
/// its first frame the success page [land]s them: each picture flies to its
/// place in the pile, the bottom card first.
class IssuedFlight {
  IssuedFlight._();

  /// One card's flight.
  static const duration = Flight.carryShort;

  /// Before the first card leaves.
  static const _wait = Duration(milliseconds: 40);

  static List<({GlobalKey key, Rect rect, double turn})>? _captured;

  /// How long after the card before it a card of [n] leaves.
  static Duration staggerFor(int n) =>
      Duration(microseconds: (math.min(70, 360 / n) * 1000).round());

  /// When the last of [n] cards has landed, from [land].
  static Duration landedAfter(int n) =>
      _wait + staggerFor(n) * math.max(0, n - 1) + duration;

  /// Notes where the cards at [cards] are (the fan's pictures, in the
  /// offer's order), in the overlay's coordinates. Nothing when one of
  /// them is not on screen.
  static void capture(BuildContext context, List<GlobalKey> cards) {
    _captured = null;
    final overlay = Flight.overlayBox(context);
    if (overlay == null || !overlay.hasSize) return;
    final found = <({GlobalKey key, Rect rect, double turn})>[];
    for (final key in cards) {
      final place = key.currentContext.placeIn(overlay);
      if (place == null) return;
      found.add((key: key, rect: place.rect, turn: place.turn));
    }
    // Scrolled away under the bar, they have nowhere to fly from.
    if (found.any((p) => p.rect.bottom < 0)) return;
    _captured = found;
  }

  /// Flies what was captured into the pile: [places] are the added cards in
  /// the offer's order (the key of each one's box in the pile, how high it
  /// lies there: the bottom one flies first, and its picture). The fan's
  /// cards are hidden as their copies leave. Returns the places that fly
  /// (they show as they land); the others are up to the caller.
  static Set<GlobalKey> land(
    BuildContext context, {
    required List<({GlobalKey key, int z, Widget Function(Size size) picture})>
    places,
  }) {
    final captured = _captured;
    _captured = null;
    if (captured == null || captured.length != places.length) return const {};
    final overlay = Flight.overlayBox(context);
    if (overlay == null) return const {};
    return landCards(
      context,
      [
        for (final (i, p) in places.indexed)
          (
            key: p.key,
            from: captured[i].rect,
            fromTurn: captured[i].turn,
            // Its box unturned around its middle: the copy takes the turn.
            to: (overlay) => p.key.currentContext.placeIn(overlay)?.rect,
            // How the card lies in the pile, now that it is laid out.
            toTurn: p.key.currentContext.placeIn(overlay)?.turn,
            z: p.z,
            hide: [p.key, captured[i].key],
            picture: p.picture,
          ),
      ],
      duration: duration,
      wait: _wait,
      stagger: staggerFor(places.length),
    );
  }

  /// Whether something was captured to land.
  static bool get pending => _captured != null;

  /// Forgets a capture, e.g. between tests, or when "Success" comes after
  /// another page.
  static void reset() => _captured = null;
}
