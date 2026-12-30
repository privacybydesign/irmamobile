import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../../models/credential.dart";
import "../../theme/yivi_motion.dart";
import "../../theme/yivi_palette.dart";
import "../../util/angle.dart";
import "../flight/flight.dart";
import "card_art/credential_card_art.dart";

/// The cards you get, fanned out as the picture at the top of a page: every
/// card of [cards] at 152 wide, the first in front at the right, the others
/// behind it turning away to the left. The box is as wide for three cards
/// as for ten: more cards sit closer together.
///
/// [logo] (who gives the cards) is a round badge on the lower right corner,
/// in a ring of [ring] (what the fan sits on).
///
/// With [arrive] the cards start as one stack in the middle and fan out,
/// the back card first, and the badge pops in after them; once, when the
/// fan is first shown. Asked for less motion, the fan is simply there.
class CardFan extends StatefulWidget {
  final List<Credential> cards;

  /// 34 pt round: the party's logo.
  final Widget? logo;
  final Color? ring;

  /// One key per card of [cards], on the card's picture: where it flies
  /// from afterwards (a [FlightSpot]: hidden while its copy flies).
  final List<GlobalKey>? cardKeys;
  final bool arrive;

  /// The cards in grey: they are no longer in the app.
  final bool greyedOut;

  /// Each card shows its main value ([ownCardHint]): cards being added.
  final bool showValues;

  /// Per card of [cards], the values its picture does not show
  /// ([CredentialCardArt.obscured]); null when every card shows all.
  final List<Set<String>>? obscured;

  const CardFan({
    super.key,
    required this.cards,
    this.logo,
    this.ring,
    this.cardKeys,
    this.arrive = false,
    this.greyedOut = false,
    this.obscured,
    this.showValues = false,
  }) : assert(cardKeys == null || cardKeys.length == cards.length),
       assert(obscured == null || obscured.length == cards.length);

  static const double cardWidth = 152;
  static const double cardHeight = cardWidth / CredentialCardArt.aspectRatio;

  /// The badge: 40 with its 3 pt ring, 6 past the box's right edge and 12
  /// under its bottom edge.
  static const double badgeSize = 40;
  static const double badgeRing = 3;
  static const double logoSize = badgeSize - 2 * badgeRing;

  /// How far under the box the badge reaches.
  static const double badgeBelow = 12;

  /// The box around a fan of [n] cards.
  static Size sizeFor(int n) => switch (n) {
    <= 1 => const Size(168, 104),
    2 => const Size(232, 104),
    _ => const Size(284, 108),
  };

  /// Where card [i] of [n] is in the box, counted from the back (the last
  /// card of the list is 0, the first, in front, is `n - 1`), and how far
  /// it is turned, in radians.
  static ({Offset offset, double turn}) placementOf(int i, int n) {
    // One card stands upright.
    if (n <= 1) return (offset: const Offset(8, 4), turn: 0);
    if (n == 2) {
      return i == 0
          ? (offset: const Offset(4, 2), turn: radians(-5))
          : (offset: const Offset(74, 7), turn: radians(3));
    }
    final t = i / (n - 1);
    return (
      offset: Offset(4 + 124 * t, 6 - 16 * t + 19 * t * t),
      turn: radians(-7 + 12 * t),
    );
  }

  /// How long after the card before it a card starts fanning out.
  static Duration staggerFor(int n) =>
      Duration(microseconds: (math.min(60, 300 / n) * 1000).round());

  @override
  State<CardFan> createState() => _CardFanState();
}

class _CardFanState extends State<CardFan> with SingleTickerProviderStateMixin {
  /// Before the first card moves.
  static const _wait = Duration(milliseconds: 120);

  /// One card's way out of the stack.
  static const _move = Duration(milliseconds: 620);

  /// The badge: this long after the last card starts, and its pop.
  static const _logoAfter = Duration(milliseconds: 260);
  static const _logoPop = Duration(milliseconds: 320);

  AnimationController? _controller;

  int get _n => widget.cards.length;

  Duration get _total =>
      _wait + CardFan.staggerFor(_n) * math.max(0, _n - 1) + _logoAfter + _move;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.arrive || _controller != null) return;
    final controller = _controller = AnimationController(
      vsync: this,
      duration: _total,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.value = 1;
    } else {
      controller.forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  /// How far [part], which starts at [from] and takes [length], is at the
  /// controller's [value]: 0 before it, 1 after it.
  double _progress(double value, Duration from, Duration length) {
    final total = _total.inMicroseconds;
    final at = value * total - from.inMicroseconds;
    return (at / length.inMicroseconds).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final n = _n;
    // One card stands alone: all of it, as wide as a card of the fan but
    // never taller than wide. The box grows with it.
    final alone = n == 1
        ? CredentialCardArt.wholeSizeIn(
            context,
            widget.cards.first,
            const Size.square(CardFan.cardWidth),
          )
        : null;
    final card = alone ?? const Size(CardFan.cardWidth, CardFan.cardHeight);
    final box = alone == null
        ? CardFan.sizeFor(n)
        : Size(
            CardFan.sizeFor(1).width,
            math.max(CardFan.sizeFor(1).height, alone.height + 8),
          );
    final keys = widget.cardKeys;
    // Painted once: the card's picture does not change while it moves.
    final pictures = [
      // From the back: the last card of the list first.
      for (var i = 0; i < n; i++)
        RepaintBoundary(
          // Hidden while a flight carries it off.
          child: FlightSpot.maybe(
            keys?[n - 1 - i],
            CredentialCardArt(
              credential: widget.cards[n - 1 - i],
              width: card.width,
              // Cards that overlap show the top of a taller one.
              tall: alone == null ? TallCard.top : TallCard.whole,
              hintText: widget.showValues
                  ? ownCardHint(widget.cards[n - 1 - i])
                  : null,
              greyedOut: widget.greyedOut,
              obscured: widget.obscured?[n - 1 - i] ?? const {},
            ),
          ),
        ),
    ];
    final logo = widget.logo;
    final ring = widget.ring ?? YiviPalette.of(context).background;
    final badge = logo == null
        ? null
        // It goes as the cards are carried off.
        : ValueListenableBuilder<Set<Key>>(
            valueListenable: Flight.hidden,
            builder: (context, hidden, child) => AnimatedScale(
              scale: keys != null && keys.any(hidden.contains) ? 0 : 1,
              duration: YiviMotion.quick,
              curve: YiviMotion.leave,
              child: child,
            ),
            child: Container(
              key: const Key("card_fan_badge"),
              width: CardFan.badgeSize,
              height: CardFan.badgeSize,
              padding: const EdgeInsets.all(CardFan.badgeRing),
              decoration: BoxDecoration(shape: BoxShape.circle, color: ring),
              child: logo,
            ),
          );

    Widget fan(double value) {
      final stagger = CardFan.staggerFor(n);
      // The stack the cards start as: in the middle, 24 low, a little
      // smaller, straight.
      final start = Offset(
        (box.width - card.width) / 2,
        (box.height - card.height) / 2 + 24,
      );
      return SizedBox.fromSize(
        size: box,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < n; i++)
              () {
                final placement = CardFan.placementOf(i, n);
                // The card alone: in the middle of the box.
                final to = alone == null
                    ? placement
                    : (
                        offset: Offset(
                          (box.width - card.width) / 2,
                          placement.offset.dy,
                        ),
                        turn: placement.turn,
                      );
                final t = YiviMotion.overshoot.transform(
                  _progress(value, _wait + stagger * i, _move),
                );
                final at = Offset.lerp(start, to.offset, t)!;
                return Positioned(
                  left: at.dx,
                  top: at.dy,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..rotateZ(to.turn * t)
                      ..scaleByDouble(0.82 + 0.18 * t, 0.82 + 0.18 * t, 1, 1),
                    child: pictures[i],
                  ),
                );
              }(),
            if (badge != null)
              Positioned(
                right: -6,
                bottom: -CardFan.badgeBelow,
                child: Transform.scale(
                  scale: YiviMotion.overshoot.transform(
                    _progress(
                      value,
                      _wait + stagger * math.max(0, n - 1) + _logoAfter,
                      _logoPop,
                    ),
                  ),
                  child: badge,
                ),
              ),
          ],
        ),
      );
    }

    final controller = _controller;
    return ExcludeSemantics(
      child: controller == null
          ? fan(1)
          : AnimatedBuilder(
              animation: controller,
              builder: (context, _) => fan(controller.value),
            ),
    );
  }
}
