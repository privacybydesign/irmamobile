import "dart:math";
import "dart:ui";

import "package:flutter/foundation.dart";

import "card_origin.dart";

/// What is measured once, when a card is tapped: everything the transition
/// needs, so nothing is measured again while it runs. A tile (a list row, a
/// grid cell, a notification) is a stack of one: one rect, [picked] 0.
class TransitionSnapshot {
  /// Where the card opens from.
  final CardOrigin origin;

  /// The card shown (changes when a sibling is picked while it is open).
  final String hash;

  /// The tapped card's place in the stack; 0 for a tile.
  final int picked;

  /// Every card of the stack where it rests, from the top of the screen; for
  /// a tile its one picture.
  final List<Rect> cards;

  /// Where the picked card rests on the details page.
  final Rect target;

  final double screenHeight;

  const TransitionSnapshot({
    required this.origin,
    required this.hash,
    required this.picked,
    required this.cards,
    required this.target,
    required this.screenHeight,
  });

  int get count => cards.length;

  /// The first card whose strip is on screen: the sinking counts from it
  /// (the ones scrolled off the top are not seen).
  int get firstSeen {
    for (var i = 0; i < picked; i++) {
      final strip = i + 1 < count ? cards[i + 1].top : cards[i].bottom;
      if (strip > 0) return i;
    }
    return picked;
  }
}

/// Where a card of the stack is drawn, apart from where it rests.
class CardPose {
  final double dy;
  final double scale;
  final double opacity;

  /// How dark (0 to 1).
  final double darken;

  const CardPose({
    this.dy = 0,
    this.scale = 1,
    this.opacity = 1,
    this.darken = 0,
  });

  static const rest = CardPose();
}

/// Where everything is during a card's transition, at a time: a pure
/// function of the snapshot, the motion settings and the time. The one
/// place the order of things is decided.
///
/// Every part has a progress, 0 at rest in the list and 1 open: the picked
/// card and its details, each card above (sinking), each card below
/// (falling). Opening, every part starts at the tap and rides the same
/// spring, in the same time: the screen moves as one. Only its bounce is a
/// part's own ([damping]): it grows with how far the part goes, but levels
/// off, so a card from the bottom of a long stack does not shoot past its
/// place and the cards below do not come up past theirs. Closing, a part
/// starts at the close, from wherever it was then, on the same spring.
class Choreography {
  final TransitionSnapshot snapshot;
  final CardMotion motion;

  const Choreography(this.snapshot, this.motion);

  int get _picked => snapshot.picked;

  /// How far the picked card is on its way when what is around it (the
  /// header, the tab's other rows) is gone, and the details start to come.
  static const _othersGone = 0.35;

  /// How far the picked card goes: from its place to the details.
  double get _rise => (snapshot.target.top - snapshot.cards[_picked].top).abs();

  /// How far, at most, a part runs past its place before it comes back
  /// (points). A short way bounces as the motion says, by a share of the
  /// way; a longer one bounces further, but ever less so, up to this: a
  /// card from far lands harder than one from near, never wildly.
  static const double _pastPlace = 16;

  /// Seconds the spring of [part] takes: the picked card and the cards
  /// below move as one, in the same time, however far they go.
  double response(CardPart part) =>
      part == CardPart.above ? motion.aboveDuration : motion.duration;

  /// The damping ratio of the spring of [part] (1: no bounce): the
  /// motion's own, more where its bounce would carry the part further
  /// past its place than [_pastPlace] allows for its way.
  double damping(CardPart part) {
    final z = motion.damping;
    final way = switch (part) {
      CardPart.above => 0.0,
      CardPart.picked => _rise,
      CardPart.below => _drop,
    };
    if (z >= 1 || way <= 0) return z;
    // The share of its way the motion's spring runs past its end.
    final share = exp(-pi * z / sqrt(1 - z * z));
    final past = _pastPlace * (1 - exp(-share * way / _pastPlace));
    final l = -log(past / way);
    return max(z, l / sqrt(pi * pi + l * l));
  }

  CardPart partOf(int i) => i < _picked
      ? CardPart.above
      : i > _picked
      ? CardPart.below
      : CardPart.picked;

  /// A damped spring from 0 to 1, [ms] after it started, starting at
  /// [velocity] (of the whole way per second: a finger let go), as [part]
  /// takes it ([response], [damping]).
  ///
  /// What is left of the way near the end (its last tremble, under a
  /// hundredth) is taken away over the last [_landingMs], so at [settled]
  /// everything is exactly where it goes: what draws it from then on (the
  /// stack, the open details) takes over without a tick.
  double spring(
    double ms, {
    double velocity = 0,
    CardPart part = CardPart.picked,
  }) {
    if (ms <= 0) return 0;
    final t = ms / 1000, z = damping(part), w = 2 * pi / response(part);
    final left = z >= 1
        ? exp(-w * t) * (1 + (w - velocity) * t)
        : () {
            final wd = w * sqrt(1 - z * z);
            return exp(-z * w * t) *
                (cos(wd * t) + ((z * w - velocity) / wd) * sin(wd * t));
          }();
    final end = ((settled.inMilliseconds - ms) / _landingMs).clamp(0.0, 1.0);
    return 1 - left * end * end * (3 - 2 * end);
  }

  /// How long before [settled] the spring's leftover starts to go.
  static const double _landingMs = 150;

  /// How long until everything is at rest (opening or closing): the
  /// spring within 0.1% of its end, so the page that takes over (or the
  /// stack) does not jump by what is left of it.
  Duration get settled {
    var settle = 0.0;
    for (final part in CardPart.values) {
      final w = 2 * pi / response(part);
      settle = max(settle, 6900 / (max(damping(part), 0.3) * w));
    }
    return Duration(milliseconds: min(settle, 3000).round());
  }

  /// Progress of part [i], [ms] after the tap, or after it was let go (held
  /// by a finger) to open again, coming from [from] (0 at rest).
  double opening(int i, double ms, double from) =>
      from + (1 - from) * spring(ms, part: partOf(i));

  /// Progress of part [i], [ms] after the close, coming from [from] (its
  /// progress when the close began), on the same spring: it lands with the
  /// same little bounce (below 0 near the end).
  double closing(int i, double ms, double from) =>
      from * (1 - spring(ms, part: partOf(i)));

  /// A card of the stack (not the picked one) at progress [p].
  CardPose pose(int i, double p) {
    if (i < _picked) {
      // Past its place (the bounce) it rises a little out of the page.
      final s = p.clamp(-0.35, 1.2);
      return CardPose(
        dy: 60 * s,
        scale: 1 - 0.14 * s,
        // Gone before the bar's band lets go (the last quarter of the
        // way): a card scrolled under the bar never shows through it.
        opacity: (1 - s / _aboveGone).clamp(0.0, 1.0),
        darken: 0.35 * s.clamp(0.0, 1.0),
      );
    }
    if (i > _picked) return CardPose(dy: _drop * p);
    return CardPose.rest;
  }

  /// How far on its way a card above the picked one is out of sight.
  static const _aboveGone = 0.7;

  /// How far the cards below fall: far enough that the first of them
  /// leaves the screen.
  double get _drop {
    final next = _picked + 1;
    if (next >= snapshot.count) return 0;
    return snapshot.screenHeight - snapshot.cards[next].top + 32;
  }

  /// The search field and title: they go and come with the uppermost card
  /// in sight ([top], its progress), both ways, so there is never a hole
  /// above the stack; with no card above the picked one, in the first third
  /// of its way ([picked]).
  double headerOpacity({required double picked, required double top}) {
    if (snapshot.firstSeen < _picked) return 1 - top.clamp(0.0, 1.0);
    return 1 - (picked / _othersGone).clamp(0.0, 1.0);
  }

  /// The tab around a tile (its rows, title, banner) at the picked card's
  /// progress [picked]: gone by 35 % of the way, back as the card lands. All
  /// there for the stack (its cards and header follow on their own).
  double othersOpacity(double picked) =>
      snapshot.origin.isStack ? 1 : 1 - (picked / _othersGone).clamp(0.0, 1.0);

  /// The band and the details under the card at the picked card's progress
  /// [picked]. The stack: there opening, faded out in the first half of the
  /// way back. A tile: in from 35 % to 100 % of the way, out the same way.
  double detailsOpacity(double picked, {required bool closing}) {
    if (snapshot.origin.isStack) {
      return closing ? ((picked - 0.5) / 0.5).clamp(0.0, 1.0) : 1;
    }
    return ((picked - _othersGone) / (1 - _othersGone)).clamp(0.0, 1.0);
  }
}

/// The parts of a transition, each on a spring of its own: the cards above
/// the picked one, the picked card with its details, the cards below.
enum CardPart { above, picked, below }

/// How a card opening from the stack moves (Wallet depth).
@immutable
class CardMotion {
  /// Of the spring, as iOS sets it: seconds it takes (the card and the
  /// cards below).
  final double duration;

  /// Of the spring: 0 settles without a bounce, more bounces more.
  final double bounce;

  /// Seconds the cards above take: slower, the pile settles behind the
  /// card.
  final double aboveDuration;

  const CardMotion({
    required this.duration,
    required this.bounce,
    required this.aboveDuration,
  });

  /// "Wallet", as picked on the prototype (2026-10-31).
  static const defaults = CardMotion(
    duration: 0.35,
    bounce: 0.3,
    aboveDuration: 0.4,
  );

  /// The spring's damping ratio (1 settles without a bounce).
  double get damping => 1 - bounce;
}
