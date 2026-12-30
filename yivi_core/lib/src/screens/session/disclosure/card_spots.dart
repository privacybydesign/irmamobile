import "package:collection/collection.dart";
import "package:flutter/rendering.dart" show RenderFractionalTranslation;
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/session_state.dart";
import "../../../util/card_movement.dart";
import "../../../util/laid_out_box.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/flight/flight.dart";

/// The pages whose cards have places in [CardSpots]: "Eerst toevoegen", the
/// overview, "Kies wat je deelt", and the choice of one card or combination.
enum SpotPage { add, overview, change, choice }

/// The places of the disclosure screens where a card's picture is drawn,
/// per page and card hash, so one card is seen to travel between them
/// (2.8): it is never drawn at its new place first.
class CardSpots {
  final _keys = <(SpotPage, String), GlobalKey>{};

  /// How the cards lay when [boxes] last measured them (a fanned pile), by
  /// page and hash: where a flight from there starts turned.
  final _turns = <(SpotPage, String), double>{};

  /// Where the card with [hash] is drawn on [page].
  GlobalKey of(SpotPage page, String hash) =>
      _keys[(page, hash)] ??= GlobalKey(debugLabel: "spot_${page.name}_$hash");

  /// Where [card], a card in the wallet, may be drawn on [page]: the request
  /// knows it by one of its instances ([Credential.credentialInstanceIds]),
  /// not always by the wallet's hash. Only the one it is drawn by has a
  /// place on screen.
  List<GlobalKey> ofCard(SpotPage page, Credential card) => [
    for (final hash in {card.hash, ...card.credentialInstanceIds.values})
      of(page, hash),
  ];

  /// Where the card with [hash] is drawn on [page], the first time it is
  /// drawn while building [drawn] (the hashes drawn so far on the page);
  /// null after that: a card drawn twice on a page has one place.
  GlobalKey? firstOf(SpotPage page, String hash, Set<String> drawn) =>
      drawn.add(hash) ? of(page, hash) : null;

  /// The boxes of the cards on [page] that are on screen now, by hash: as
  /// they would lie unturned, around the same middle (see [_placeOf]).
  Map<String, Rect> boxes(BuildContext context, SpotPage page) {
    final overlay = Flight.overlayBox(context);
    if (overlay == null) return const {};
    final result = <String, Rect>{};
    for (final MapEntry(:key, :value) in _keys.entries) {
      if (key.$1 != page) continue;
      final place = _placeOf(value, overlay);
      if (place == null) continue;
      result[key.$2] = place.rect;
      _turns[key] = place.turn;
    }
    return result;
  }

  /// Where the card at [key] is in [overlay], unturned, and its turn: a
  /// flight to that box with that turn ends exactly on the card.
  static ({Rect rect, double turn})? _placeOf(
    GlobalKey key,
    RenderBox overlay,
  ) => key.currentContext.placeIn(overlay);

  /// [_placeOf] as it will be once the pages around it stop moving: without
  /// the slides between it and [overlay] (a page sliding in, the page under
  /// it sliding back), which all come to rest at nothing.
  static Rect? _settledPlaceOf(GlobalKey key, RenderBox overlay) {
    final place = _placeOf(key, overlay);
    final box = key.currentContext?.findRenderObject();
    if (place == null || box == null) return null;
    var shift = Offset.zero;
    for (var node = box.parent; node != null; node = node.parent) {
      if (node == overlay) break;
      if (node is RenderFractionalTranslation && node.hasSize) {
        shift += Offset(
          node.translation.dx * node.size.width,
          node.translation.dy * node.size.height,
        );
      }
    }
    return place.rect.shift(-shift);
  }

  /// Where the first of [keys] on screen will be once the pages around it
  /// stop moving ([_settledPlaceOf]): for a flight that lands on a page that
  /// slides back into view as another goes.
  static FlightTarget settledBoxOfAny(List<GlobalKey> keys) => (overlay) {
    for (final key in keys) {
      if (_settledPlaceOf(key, overlay) case final box?) return box;
    }
    return null;
  };

  /// [keys] in the order they are painted under [root]: the last is on top.
  static List<GlobalKey> _paintOrder(
    Iterable<GlobalKey> keys,
    RenderObject root,
  ) {
    final byBox = <RenderObject, GlobalKey>{
      for (final k in keys)
        if (k.currentContext?.findRenderObject() case final RenderObject r)
          r: k,
    };
    final order = <GlobalKey>[];
    void visit(RenderObject node) {
      if (byBox[node] case final k?) order.add(k);
      if (order.length < byBox.length) node.visitChildren(visit);
    }

    visit(root);
    return order;
  }

  /// The cards at [boxes] on page [from] fly to their places on page [to]
  /// while the pages slide, landing where those will be once they stop.
  bool carryBetweenPages(
    BuildContext context,
    Map<String, Rect> boxes, {
    required SpotPage from,
    required SpotPage to,
    required Credential? Function(String hash) art,
  }) => carry(
    context,
    from: boxes,
    page: to,
    fromPage: from,
    settled: true,
    art: art,
  );

  /// Flies the cards at [from] (boxes by hash, taken before the page
  /// changed) to their places on [page], which are hidden until they land.
  /// Their places on [fromPage] are hidden while they fly, so a card is
  /// never seen twice. [settled]: to where its place will be once the pages
  /// stop sliding (a
  /// page pushed over another, or popped).
  /// It lands turned as its place is, and the cards lie on top of each
  /// other in the order they are drawn there. Call [boxes] for [fromPage]
  /// first. Call before the change that builds [page]; the flights
  /// start once it has laid out. A card without a place on [page] does not
  /// fly. [art]: the card to draw in flight, by hash. Whether any card flies.
  bool carry(
    BuildContext context, {
    required Map<String, Rect> from,
    required SpotPage page,
    SpotPage? fromPage,
    bool settled = false,
    required Credential? Function(String hash) art,
  }) {
    if (from.isEmpty || CardMovement.stillIn(context)) return false;
    final keys = {for (final h in from.keys) h: of(page, h)};
    final leaving = {
      if (fromPage != null)
        for (final h in from.keys) h: of(fromPage, h),
    };
    // The places it goes to stay empty; the places it leaves are hidden as
    // its copy takes off, the frame after, so it is never gone for a frame.
    Flight.hide(keys.values);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      final overlay = Flight.overlayBox(context);
      // On top of each other as they will lie where they land, so none
      // changes places as it is put down.
      final painted = overlay == null
          ? keys.values.toList()
          : _paintOrder(keys.values, overlay);
      int zOf(GlobalKey k) {
        final i = painted.indexOf(k);
        return i < 0 ? painted.length : i;
      }

      for (final MapEntry(key: hash, value: rect) in from.entries) {
        final to = keys[hash]!;
        final c = art(hash);
        if (c == null || to.currentContext == null || !context.mounted) {
          Flight.show([to, ?leaving[hash]]);
          continue;
        }
        final landing = overlay == null ? null : _placeOf(to, overlay);
        Flight.start(
          context,
          fromRect: rect,
          to: settled
              ? (overlay) => _settledPlaceOf(to, overlay)
              : (overlay) => _placeOf(to, overlay)?.rect,
          keys: Flight.carryKeys(
            startTurn: fromPage == null ? 0 : _turns[(fromPage, hash)] ?? 0,
            endTurn: landing?.turn ?? 0,
          ),
          duration: Flight.carryShort,
          lift: Flight.liftCarried,
          shadow: Flight.shadowCarried,
          radius: Flight.carriedRadius,
          hide: [to, ?leaving[hash]],
          // Under the page's bars, as its content: not over their buttons.
          clip: Flight.contentOf(to),
          z: zOf(to),
          copyKey: Key("spot_flight_$hash"),
          copy: (context, frame) =>
              CardArtFrame(credential: c, size: frame.size),
        );
      }
    });
    return true;
  }
}

/// A page ([over]) opened over another ([under]), the cards on both flying to
/// their places on it as it slides in, and back as it goes.
class CarriedPage {
  final CardSpots spots;
  final SpotPage under;
  final SpotPage over;

  /// The card to draw in flight, by hash.
  final Credential? Function(String hash) art;

  CarriedPage({
    required this.spots,
    required this.under,
    required this.over,
    required this.art,
  });

  /// The page's route, while it is open.
  Route<void>? get route => _route;
  Route<void>? _route;

  bool get isOpen => _route?.isActive ?? false;

  /// Opens [route] with [push]; the cards at [boxes] fly, all those on
  /// [under] when null.
  void open(
    BuildContext context,
    Route<void> route, {
    required Future<void> Function(Route<void> route) push,
    Map<String, Rect>? boxes,
  }) {
    final from = boxes ?? spots.boxes(context, under);
    _route = route;
    push(route).whenComplete(() {
      if (_route == route) _route = null;
    });
    spots.carryBetweenPages(context, from, from: under, to: over, art: art);
  }

  /// Takes the page away when it is on top; the cards at [boxes] fly back,
  /// all those on [over] when null. A swipe takes the page away under the
  /// finger instead, its cards with it.
  void close(BuildContext context, {Map<String, Rect> Function()? boxes}) {
    final route = _route;
    if (route == null || !route.isCurrent) return;
    final from = boxes?.call() ?? spots.boxes(context, over);
    route.navigator?.pop();
    spots.carryBetweenPages(context, from, from: over, to: under, art: art);
  }
}

/// The candidate of [plan] with [hash], if any.
SelectableCredentialInstance? candidateOf(DisclosurePlan? plan, String hash) =>
    plan?.slots
        .expand((slot) => slot.candidates)
        .firstWhereOrNull((c) => c.hash == hash);
