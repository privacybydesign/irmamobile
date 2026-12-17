import "dart:math";
import "dart:ui";

import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/screens/data/card_transition/card_origin.dart";
import "package:yivi_core/src/screens/data/card_transition/choreography.dart";

void main() {
  // Twelve cards, 56 apart, the list scrolled so the first two are off the
  // top; the fifth (index 4) is tapped.
  final cards = [
    for (var i = 0; i < 12; i++) Rect.fromLTWH(16, -60 + i * 56.0, 358, 226),
  ];
  final snapshot = TransitionSnapshot(
    origin: CardOrigin.stack,
    hash: "picked",
    picked: 4,
    cards: cards,
    target: const Rect.fromLTWH(16, 120, 358, 226),
    screenHeight: 844,
  );
  const motion = CardMotion(duration: 0.5, bounce: 0.4, aboveDuration: 0.6);
  final c = Choreography(snapshot, motion);

  test("the spring ends exactly where it goes: nothing is left at `settled` "
      "for whoever draws the card next", () {
    final end = c.settled.inMilliseconds.toDouble();
    expect(c.spring(end), 1);
    expect(c.spring(end, part: CardPart.above), 1);
    expect(c.spring(end, velocity: 12), 1);
    // Until shortly before, it is the spring itself (its bounce).
    expect(c.spring(_peak(c)), greaterThan(1.02));
  });

  test("everything is at rest by `settled`", () {
    final end = c.settled.inMilliseconds.toDouble();
    for (var i = 0; i < 12; i++) {
      expect(c.opening(i, end, 0), closeTo(1, 0.002), reason: "card $i open");
      expect(c.closing(i, end, 1), closeTo(0, 0.002), reason: "card $i closed");
    }
  });

  test("closing from halfway through the opening starts where it was", () {
    const at = 150.0;
    for (var i = 0; i < 12; i++) {
      final from = c.opening(i, at, 0);
      expect(c.closing(i, 0, from), from, reason: "no jump for card $i");
    }
  });

  test("closing lands with the same little bounce as opening", () {
    var lowest = 1.0;
    for (var ms = 0.0; ms < 1500; ms += 5) {
      final p = c.closing(4, ms, 1);
      if (p < lowest) lowest = p;
    }
    expect(lowest, lessThan(0));
    expect(lowest, closeTo(1 - c.spring(_peak(c)), 1e-6));
  });

  test("a spring let go with a speed starts at that speed", () {
    const v = 4.0;
    final early = c.spring(1, velocity: v) / 0.001;
    expect(early, closeTo(v, 0.1));
    expect(
      c.spring(c.settled.inMilliseconds.toDouble(), velocity: v),
      closeTo(1, 0.01),
    );
  });

  test("opening again goes on from where it was held", () {
    expect(c.opening(5, 0, 0.4), 0.4);
    final end = c.settled.inMilliseconds.toDouble();
    expect(c.opening(5, end, 0.4), closeTo(1, 0.01));
    expect(c.opening(2, end, 0.4), closeTo(1, 0.01));
  });

  test("the cards below fall far enough to leave the screen", () {
    final next = cards[5].top + c.pose(5, 1).dy;
    expect(next, greaterThanOrEqualTo(844));
    // All by the same distance: they keep their spacing.
    expect(c.pose(9, 1).dy, c.pose(5, 1).dy);
  });

  test("the cards above take their own, slower time", () {
    const ms = 120.0;
    expect(c.opening(2, ms, 0), lessThan(c.opening(4, ms, 0)));
  });

  test("the cards above bounce too: past their place they rise", () {
    var lowest = 1.0;
    for (var ms = 0.0; ms < 1500; ms += 5) {
      final p = c.closing(3, ms, 1);
      if (p < lowest) lowest = p;
    }
    expect(lowest, lessThan(0));
    final pose = c.pose(3, lowest);
    expect(pose.dy, lessThan(0));
    expect(pose.scale, greaterThan(1));
    expect(pose.opacity, 1);
  });

  group("near and far feel alike", () {
    // The lowest card of a long stack: 520 to go to the details.
    final far = Choreography(
      TransitionSnapshot(
        origin: CardOrigin.stack,
        hash: "far",
        picked: 11,
        cards: [
          for (var i = 0; i < 12; i++)
            Rect.fromLTWH(16, 24 + i * 56.0, 358, 226),
        ],
        target: const Rect.fromLTWH(16, 120, 358, 226),
        screenHeight: 844,
      ),
      motion,
    );
    // The top card: 96 to go, and eleven cards below that fall 700.
    final near = Choreography(
      TransitionSnapshot(
        origin: CardOrigin.stack,
        hash: "near",
        picked: 0,
        cards: far.snapshot.cards,
        target: far.snapshot.target,
        screenHeight: 844,
      ),
      motion,
    );
    double most(Choreography c, CardPart part) {
      var best = 0.0;
      for (var ms = 0.0; ms < 3000; ms += 2) {
        best = max(best, c.spring(ms, part: part));
      }
      return best;
    }

    test("the card and the cards below take the same time, near or far", () {
      for (final c in [near, far]) {
        expect(c.response(CardPart.picked), motion.duration);
        expect(c.response(CardPart.below), motion.duration);
      }
    });

    test("a card from far runs further past its place than one from near, "
        "but never more than 16 points", () {
      final fromFar = (most(far, CardPart.picked) - 1) * 520;
      final fromNear = (most(near, CardPart.picked) - 1) * 96;
      expect(fromFar, greaterThan(fromNear));
      expect(fromFar, lessThan(16));
      expect(fromFar, greaterThan(12));
      // A short way (44) bounces nearly as the motion says.
      expect(c.damping(CardPart.picked), closeTo(motion.damping, 0.03));
    });

    test("the cards below land with a bounce too, of at most 16 points", () {
      final drop = near.pose(1, 1).dy;
      var lowest = 1.0;
      for (var ms = 0.0; ms < 3000; ms += 2) {
        lowest = min(lowest, near.closing(3, ms, 1));
      }
      expect(lowest, lessThan(0));
      expect(-lowest * drop, lessThan(16));
      expect(-lowest * drop, greaterThan(10));
    });

    test("a card above is out of sight before the bar's band lets go", () {
      expect(far.pose(2, 0.7).opacity, 0);
      expect(far.pose(2, 0.35).opacity, closeTo(0.5, 1e-9));
      // The band is whole until the uppermost card is 75 % on its way.
      expect(far.headerOpacity(picked: 1, top: 0.7) * 4, greaterThan(1));
    });
  });

  test("the header goes and comes with the uppermost card", () {
    expect(c.headerOpacity(picked: 0.5, top: 0.8), closeTo(0.2, 1e-9));
    expect(c.headerOpacity(picked: 0.9, top: 0), 1);
  });

  test("the stack: the details are there opening, gone in the first half "
      "of closing; nothing else fades", () {
    expect(c.detailsOpacity(0.1, closing: false), 1);
    expect(c.detailsOpacity(1, closing: true), 1);
    expect(c.detailsOpacity(0.75, closing: true), closeTo(0.5, 1e-9));
    expect(c.detailsOpacity(0.5, closing: true), 0);
    expect(c.othersOpacity(0.5), 1);
  });

  group("a tile is a stack of one", () {
    final tile = Choreography(
      const TransitionSnapshot(
        origin: CardOrigin.listRow,
        hash: "row",
        picked: 0,
        cards: [Rect.fromLTWH(24, 500, 88, 55.5)],
        target: Rect.fromLTWH(16, 120, 358, 226),
        screenHeight: 844,
      ),
      motion,
    );

    test("nothing sinks or falls, nothing waits", () {
      expect(tile.snapshot.firstSeen, 0);
      expect(tile.pose(0, 1).dy, 0);
      final end = tile.settled.inMilliseconds.toDouble();
      expect(tile.opening(0, end, 0), closeTo(1, 0.002));
    });

    test("the header goes in the first 35 % of the way", () {
      expect(tile.headerOpacity(picked: 0, top: 0), 1);
      expect(tile.headerOpacity(picked: 0.35, top: 0.35), 0);
    });

    test("the tab around it goes by 35 % and comes back as it lands", () {
      expect(tile.othersOpacity(0), 1);
      expect(tile.othersOpacity(0.175), closeTo(0.5, 1e-9));
      expect(tile.othersOpacity(0.35), 0);
      expect(tile.othersOpacity(1), 0);
    });

    test("the details come in from 35 % to 100 %, and go the same way", () {
      for (final closing in [false, true]) {
        expect(tile.detailsOpacity(0.35, closing: closing), 0);
        expect(
          tile.detailsOpacity(0.675, closing: closing),
          closeTo(0.5, 1e-9),
        );
        expect(tile.detailsOpacity(1, closing: closing), 1);
      }
    });
  });
}

/// When the spring peaks (its largest value).
double _peak(Choreography c) {
  var best = 0.0, at = 0.0;
  for (var ms = 0.0; ms < 1500; ms += 5) {
    final v = c.spring(ms);
    if (v > best) {
      best = v;
      at = ms;
    }
  }
  return at;
}
