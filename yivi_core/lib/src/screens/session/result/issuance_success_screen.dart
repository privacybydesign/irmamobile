import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../routing/navigation.dart";
import "../../../theme/yivi_motion.dart";
import "../../../theme/yivi_space.dart";
import "../../../theme/yivi_tone.dart";
import "../../../util/after_frame.dart";
import "../../../util/i18n.dart";
import "../../../widgets/buttons/pill_buttons.dart";
import "../../../widgets/credential_card/card_art/credential_card_art.dart";
import "../../../widgets/credential_card/received_check.dart";
import "../../../widgets/feedback/dialog.dart";
import "../../../widgets/flight/flight.dart";
import "../../data/wallet/issuance_flight.dart";
import "done_flight.dart";
import "issued_flight.dart";
import "received_card_pile.dart";
import "session_result.dart";

/// "Success" after adding cards: the card with a green check, or the pile
/// of cards with one check for several.
///
/// Inside a request ([backTo] is its requestor), it says that the request
/// comes next and the button goes back to it.
class IssuanceSuccessScreen extends StatefulWidget {
  final VoidCallback onDismiss;

  /// The credentials just added.
  final List<Credential> credentials;

  /// On "OK" a card flies into the data tab instead of the screen closing
  /// as usual. Off when the session returns somewhere else.
  final bool flyHome;

  /// The requestor of the request this issuance was for, if any.
  final String? backTo;

  const IssuanceSuccessScreen({
    super.key,
    required this.onDismiss,
    this.credentials = const [],
    this.flyHome = false,
    this.backTo,
  });

  @override
  State<IssuanceSuccessScreen> createState() => _IssuanceSuccessScreenState();
}

class _IssuanceSuccessScreenState extends State<IssuanceSuccessScreen> {
  late final _cardKeys = [
    for (final (i, _) in widget.credentials.indexed)
      GlobalKey(debugLabel: "received_card_$i"),
  ];

  void _done() {
    if (widget.flyHome && _fly()) {
      // The curtain hides the switch, so no pop animation.
      context.goHomeScreenWithoutTransition();
    } else {
      widget.onDismiss();
    }
  }

  /// Flies the received card that now leads the data tab, if any.
  bool _fly() => IssuanceFlight.startFirstOf(
    context,
    received: widget.credentials,
    sources: _cardKeys,
  );

  @override
  Widget build(BuildContext context) {
    final cards = widget.credentials;
    final many = cards.length > 1;
    final back = widget.backTo;
    final params = {
      "name": cards.firstOrNull?.name ?? "",
      "count": "${cards.length}",
      "requestor": ?back,
    };
    final text = cards.isEmpty
        ? "issuance.success_feedback.text"
        : "issuance.success_feedback.added_${many ? "many" : "one"}"
              "${back == null ? "" : "_back"}";

    return SessionResult(
      onClose: _done,
      // The card (or the pile) with its check, as on "Success" in a sheet:
      // about four fifths of a phone's width (the success picture is the
      // card and 48 of room for its check).
      hero: cards.isEmpty
          ? const ToneDisc.result(
              icon: Icons.check_rounded,
              tone: YiviTone.success,
            )
          // Its own height: it fills no more than the card (or pile) does,
          // at the top of the column beside the words.
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: IssuanceReceived.heroWidth,
                  child: IssuanceReceived(cards: cards, cardKeys: _cardKeys),
                ),
              ],
            ),
      title: context.tr("issuance.success_feedback.header", params),
      text: context.tr(text, params),
      action: PrimaryPillButton(
        key: const Key("ok_button"),
        label: context.tr(
          back == null
              ? "action_feedback.ok"
              : "issuance.success_feedback.back_to",
          params,
        ),
        onPressed: _done,
      ),
    );
  }
}

/// The received card with a green check, or the pile of cards with one
/// check for several (the first card in front): the hero of the success
/// screen, and of the last page of adding a card in the Change sheet.
/// [cardKeys] (one per card) mark where a card flies from afterwards.
///
/// It settles into place from above; with [flyIn], when the offer's cards
/// were noted as the user added them ([IssuedFlight.capture]), they fly in
/// from where they lay instead, and the check pops on as the front one
/// lands.
class IssuanceReceived extends StatefulWidget {
  final List<Credential> cards;
  final List<GlobalKey> cardKeys;
  final bool flyIn;

  const IssuanceReceived({
    super.key,
    required this.cards,
    required this.cardKeys,
    this.flyIn = false,
  }) : assert(cards.length == cardKeys.length);

  /// How far the received card is turned, in radians.
  static const double tilt = -0.035;

  /// The room beside the added card for its check.
  static const double checkRoom = 48;

  /// The width to give it: the added card, 298 wide, and [checkRoom] for
  /// its check. The same on the success screen and on "Success" in a sheet.
  static const double heroWidth = 298 + checkRoom;

  @override
  State<IssuanceReceived> createState() => _IssuanceReceivedState();
}

class _IssuanceReceivedState extends State<IssuanceReceived> {
  /// The cards fly in: nothing drops in, and the check waits for them.
  /// Also when they are on their way already: the page is built once
  /// more as it comes in.
  late bool _flown =
      widget.flyIn &&
      (IssuedFlight.pending ||
          widget.cardKeys.any(Flight.hidden.value.contains));

  @override
  void initState() {
    super.initState();
    // The issuer's logo was noted for the PIN; without one it goes nowhere.
    DoneFlight.reset();
    if (_flown && IssuedFlight.pending) {
      // The places are hidden from the first frame; the flight shows them
      // as each card lands.
      Flight.hide(widget.cardKeys);
      afterFrame(_land);
    } else if (!widget.flyIn) {
      // After another page (the PIN): what was noted is no use any more.
      IssuedFlight.reset();
    }
  }

  void _land() {
    final keys = widget.cardKeys;
    // Landed by the page as it was built before.
    if (!IssuedFlight.pending) return;
    if (!mounted) {
      IssuedFlight.reset();
      Flight.show(keys);
      return;
    }
    final n = widget.cards.length;
    final flying = IssuedFlight.land(
      context,
      places: [
        // The first card is in front: it lands last.
        for (final (i, c) in widget.cards.indexed)
          (
            key: keys[i],
            z: n - 1 - i,
            picture: (size) => CardArtFrame(
              credential: c,
              size: size,
              hintText: ownCardHint(c),
            ),
          ),
      ],
    );
    // What does not fly just shows.
    Flight.show([
      for (final k in keys)
        if (!flying.contains(k)) k,
    ]);
    if (flying.isEmpty) setState(() => _flown = false);
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    // When the front card has landed.
    final checkAfter = _flown ? IssuedFlight.landedAfter(cards.length) : null;
    return cards.length > 1
        ? _ReceivedPile(
            cards,
            cardKeys: widget.cardKeys,
            checkAfter: checkAfter,
          )
        : _ReceivedCard(
            cards.first,
            cardKey: widget.cardKeys.first,
            checkAfter: checkAfter,
          );
  }
}

/// Settles into place: drops in from above with a slight tilt. Not when
/// [still] (the cards fly in themselves).
class _Arrive extends StatelessWidget {
  /// How long the card takes to drop into its place, past it and back.
  static const _drop = Duration(milliseconds: 700);

  final bool still;
  final Widget child;

  const _Arrive({required this.child, this.still = false});

  @override
  Widget build(BuildContext context) {
    final reduceMotion = still || MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
      duration: _drop,
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - t) * -60),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// The green check on the received card's corner. With [after] it pops on
/// that long after it is first shown (as the card that flew in lands).
class _Check extends StatelessWidget {
  final double size;
  final Duration? after;

  const _Check({required this.size, required this.after});

  static const _pop = Duration(milliseconds: 320);

  @override
  Widget build(BuildContext context) {
    final check = ReceivedCheck(key: const Key("received_check"), size: size);
    final after = this.after;
    if (after == null || MediaQuery.disableAnimationsOf(context)) return check;
    final total = after + _pop;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      builder: (context, t, child) {
        final at =
            (t * total.inMicroseconds - after.inMicroseconds) /
            _pop.inMicroseconds;
        return Transform.scale(
          scale: YiviMotion.overshoot.transform(at.clamp(0.0, 1.0)),
          child: child,
        );
      },
      child: check,
    );
  }
}

/// The received card, settling into place with a green check badge.
class _ReceivedCard extends StatelessWidget {
  final Credential credential;
  final GlobalKey cardKey;
  final Duration? checkAfter;

  const _ReceivedCard(
    this.credential, {
    required this.cardKey,
    required this.checkAfter,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = (constraints.maxWidth - IssuanceReceived.checkRoom).clamp(
          0.0,
          360.0,
        );
        // All of the card, as wide as the room but never taller than wide:
        // the title and the button stay on the page.
        final width = CredentialCardArt.wholeSizeIn(
          context,
          credential,
          Size.square(room),
        ).width;
        return Center(
          child: _Arrive(
            still: checkAfter != null,
            child: Transform.rotate(
              angle: IssuanceReceived.tilt,
              child: Padding(
                padding: const EdgeInsets.all(YiviSpace.x16),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Hidden while a flight carries it off.
                    FlightSpot(
                      flightKey: cardKey,
                      child: CredentialCardArt(
                        credential: credential,
                        width: width,
                        hintText: ownCardHint(credential),
                        tall: TallCard.whole,
                      ),
                    ),
                    Positioned(
                      right: -12,
                      top: -16,
                      child: _Check(size: 56, after: checkAfter),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Several received cards as a pile, the first card in front (as the fan
/// of the permission screen has it), with one check on the front card's
/// corner, where the single card has it.
class _ReceivedPile extends StatelessWidget {
  final List<Credential> cards;
  final List<GlobalKey> cardKeys;
  final Duration? checkAfter;

  const _ReceivedPile(
    this.cards, {
    required this.cardKeys,
    required this.checkAfter,
  });

  /// The width the pile is drawn for, its cards 200 wide.
  static const double _designWidth = 320;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Smaller where there is less room (the panel of a phone held
        // sideways), so the pile and its check stay inside it.
        final width = math.min(_designWidth, constraints.maxWidth);
        // The pile tucks each card under the one before: the first card
        // last, in front.
        final pile = ReceivedCardPile(
          cards: cards.reversed.toList(),
          cardKeys: cardKeys.reversed.toList(),
          cardWidth: 200 * width / _designWidth,
        );
        final front = cards.length - 1;
        final frontLeft =
            (width - pile.cardWidth) / 2 +
            ReceivedCardPile.placementOf(front).dx;
        const check = 52.0;
        return Center(
          child: _Arrive(
            still: checkAfter != null,
            child: SizedBox(
              width: width,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  pile,
                  Positioned(
                    left: frontLeft + pile.cardWidth + 12 - check,
                    top:
                        ReceivedCardPile.margin +
                        front * ReceivedCardPile.stepFor(cards.length) -
                        16,
                    child: _Check(size: check, after: checkAfter),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
