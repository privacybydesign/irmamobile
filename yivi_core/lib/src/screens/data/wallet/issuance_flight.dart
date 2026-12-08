import "package:collection/collection.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../providers/pane_selection_provider.dart";
import "../../../providers/wallet_cards_provider.dart";
import "../../../theme/yivi_motion.dart";
import "../../../theme/yivi_palette.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/laid_out_box.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/flight/card_movement.dart";
import "../../../widgets/flight/flight.dart";
import "../../home/widgets/home_tab.dart";
import "../card_transition/card_slots.dart";

/// Where the incoming card is while it flies from the issuance success
/// screen into the data tab.
class IssuanceFlightState {
  /// The wallet instance that was just added.
  final String hash;

  /// The card is in the list (still hidden); before this the other cards
  /// have not made room for it yet.
  final bool inserted;

  const IssuanceFlightState({required this.hash, this.inserted = false});
}

/// The fly-in after an issuance: on "Done" the session closes at once, a
/// curtain in the page colour hides the switch to the data tab, and the
/// received card is carried from the success screen into the first slot
/// (a [Flight], as a card lands on the share screen: picked up as it
/// lies, turned a little, carried and put down, 950 ms), while the other
/// cards slide down to make room from the moment it is picked up. In the
/// stack they make room for all of it, as for a card dragged there
/// ([DragToArrange.incoming]), and close up over it once it is down.
///
/// The data tab and the overlay share state through a static notifier: the
/// overlay outlives the session route. The flight lands on
/// [CardSlots.flightTarget].
class IssuanceFlight {
  IssuanceFlight._();

  /// When the other cards start making room: as the card is picked up.
  static const insertAt = Duration(milliseconds: 190);

  /// The flight.
  static const duration = Duration(milliseconds: 950);

  /// How long the curtain takes to fade out.
  static const curtainFade = Duration(milliseconds: 460);

  /// How the other cards slide down to make room.
  static const curve = YiviMotion.ease;

  static final state = ValueNotifier<IssuanceFlightState?>(null);

  /// Starts the flight from the card at [source] and switches home to the
  /// data tab. Returns false without doing anything when it cannot fly: no
  /// source card, or the new card is not the first of the wallet (e.g. an
  /// instance that was replaced in place). The caller then closes the
  /// session as usual.
  ///
  /// With reduce motion on nothing flies (false): the session closes as
  /// usual.
  ///
  /// Without [curtain] the card only flies: for a start from the Add data
  /// sheet, which closes over the data tab that is already on screen.
  static bool start(
    BuildContext context, {
    required Credential received,
    required GlobalKey source,
    bool curtain = true,
  }) {
    final box = source.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || state.value != null) return false;

    final container = ProviderScope.containerOf(context, listen: false);
    final cards = container.read(walletCardsProvider);
    final card = cards.firstOrNull;
    if (card == null || card.credentialId != received.credentialId) {
      return false;
    }

    if (CardMovement.stillIn(context)) return false;

    // With other cards, the new one joins the list a little later, so they
    // visibly slide down to make room.
    state.value = IssuanceFlightState(
      hash: card.hash,
      inserted: cards.length == 1,
    );
    container.read(homeTabProvider.notifier).select(HomeTab.data);

    final palette = YiviPalette.of(context);
    final slots = CardSlots.of(context);
    var first = true;
    return Flight.start(
      context,
      from: source,
      to: (overlay) {
        final rect = _targetRect(slots, overlay, scroll: first);
        if (rect != null) first = false;
        return rect;
      },
      keys: FlightKey.carry(lift: 0.2, hold: 0.8, startTurn: -0.035),
      duration: duration,
      lift: Flight.liftCarried,
      shadow: Flight.shadowCarried,
      // The shadow rounded as the card, at every size on the way: a square
      // one showed round the corners as it landed.
      shadowRadius: (size) => CredentialCardArt.radiusFor(size.width),
      copyKey: const Key("issuance_flight_card"),
      copy: (context, frame) =>
          CredentialCardArt(credential: card, width: frame.size.width),
      backdrop: curtain
          ? (elapsed) => ColoredBox(
              color: palette.background.withValues(
                alpha:
                    1 -
                    (elapsed.inMicroseconds / curtainFade.inMicroseconds).clamp(
                      0.0,
                      1.0,
                    ),
              ),
            )
          : null,
      onTick: (elapsed) {
        final flight = state.value;
        if (flight != null && !flight.inserted && elapsed >= insertAt) {
          state.value = IssuanceFlightState(hash: flight.hash, inserted: true);
        }
      },
      // The card in the list shows as the copy lands; the copy goes two
      // frames later.
      onLanded: () => _finish(container, slots, card.hash),
    );
  }

  /// Flies whichever of the [received] cards (drawn at [sources], one key
  /// per card) now leads the data tab, if any; see [start].
  static bool startFirstOf(
    BuildContext context, {
    required List<Credential> received,
    required List<GlobalKey> sources,
    bool curtain = true,
  }) {
    final wallet = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(walletCardsProvider);
    final first = wallet.firstOrNull;
    final i = first == null
        ? 0
        : received.indexWhere((c) => c.credentialId == first.credentialId);
    if (i < 0 || i >= received.length || i >= sources.length) return false;
    return start(
      context,
      received: received[i],
      source: sources[i],
      curtain: curtain,
    );
  }

  static void _finish(
    ProviderContainer container,
    CardSlots slots,
    String hash,
  ) {
    state.value = null;
    // With a detail pane (tablet, landscape) the new card opens in it.
    final target = slots.flightTarget;
    if (target != null && target.mounted && useHomePanes(target)) {
      container.read(selectedCardProvider.notifier).select(hash);
    }
  }

  /// The first slot's rect in [overlayBox]'s coordinates, scrolling the data
  /// tab to the top the first time it is found.
  static Rect? _targetRect(
    CardSlots slots,
    RenderBox overlayBox, {
    required bool scroll,
  }) {
    final target = slots.flightTarget;
    if (target == null || !target.mounted) return null;
    if (scroll) {
      final position = Scrollable.maybeOf(target)?.position;
      if (position != null && position.pixels != position.minScrollExtent) {
        position.jumpTo(position.minScrollExtent);
      }
    }
    return target.rectIn(overlayBox);
  }

  /// Ends a flight at once, e.g. between tests.
  @visibleForTesting
  static void reset() {
    Flight.reset();
    state.value = null;
  }
}

/// Hides the incoming card in the data tab while its copy is flying.
class IssuanceFlightHidden extends StatelessWidget {
  final String hash;
  final Widget child;

  const IssuanceFlightHidden({
    super.key,
    required this.hash,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<IssuanceFlightState?>(
      valueListenable: IssuanceFlight.state,
      child: child,
      builder: (context, flight, child) => flight?.hash == hash
          ? Opacity(opacity: 0, child: ExcludeSemantics(child: child))
          : child!,
    );
  }
}

/// Leaves the incoming card out of [cards] until it may join the list.
List<Credential> withoutIncomingCard(
  List<Credential> cards,
  IssuanceFlightState? flight,
) => flight == null || flight.inserted
    ? cards
    : cards.where((c) => c.hash != flight.hash).toList();
