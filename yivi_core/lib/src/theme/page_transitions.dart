import "package:material_ui/material_ui.dart";

import "back_swipe_transitions.dart";
import "yivi_motion.dart";

/// A route of its own making that cross-fades instead, when the user asked
/// for less motion; else its own transition ([buildMotion]).
mixin ReduceMotionFade<T> on ModalRoute<T> {
  /// The route's own transition, with motion.
  Widget buildMotion(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => MediaQuery.disableAnimationsOf(context)
      ? FadeTransition(opacity: animation, child: child)
      : buildMotion(context, animation, secondaryAnimation, child);
}

/// The app's shared-axis page change: the new page comes in from
/// [shift] pt to the side, fading in, and eases into place
/// ([YiviMotion.ease]), within [incoming] of [animation]; the page it
/// covers goes [shift] pt the other way, fading out ([Curves.easeIn]),
/// within [outgoing] of [covered]. No shadow, no darkening.
///
/// [side] says which way, on every frame: 1 in from the right and out to
/// the left, -1 the other way. [linear]: under a finger, the pages follow
/// it as it is, without the curves.
class SharedAxisTransition extends StatelessWidget {
  final Animation<double> animation;
  final Animation<double> covered;
  final Curve incoming;
  final Curve outgoing;
  final double Function() side;
  final bool linear;
  final Widget child;

  const SharedAxisTransition({
    super.key,
    required this.animation,
    this.covered = kAlwaysDismissedAnimation,
    this.incoming = Curves.linear,
    this.outgoing = Curves.linear,
    required this.side,
    this.linear = false,
    required this.child,
  });

  static const shift = 30.0;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([animation, covered]),
    builder: (context, child) {
      final inT = linear
          ? incoming.transform(animation.value)
          : YiviMotion.ease.transform(incoming.transform(animation.value));
      final outT = linear
          ? outgoing.transform(covered.value)
          : Curves.easeIn.transform(outgoing.transform(covered.value));
      final dx = (shift * (1 - inT) - shift * outT) * side();
      return Opacity(
        opacity: (inT * (1 - outT)).clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(dx, 0), child: child),
      );
    },
    child: child,
  );
}

/// Wraps the platform's page transitions so that "Reduce motion" turns every
/// push into a cross-fade.
class _YiviPageTransitionsBuilder extends PageTransitionsBuilder {
  final PageTransitionsBuilder platform;

  const _YiviPageTransitionsBuilder(this.platform);

  @override
  Duration get transitionDuration => platform.transitionDuration;

  @override
  Duration get reverseTransitionDuration => platform.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      platform.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    return platform.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}

/// The iOS page transitions on iOS and Android, with a back swipe (or
/// Android's back gesture) that finishes smoothly
/// ([YiviCupertinoPageTransitionsBuilder]); elsewhere the platform's own.
/// Each wrapped in [_YiviPageTransitionsBuilder].
const yiviPageTransitionsTheme = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: _YiviPageTransitionsBuilder(
      YiviCupertinoPageTransitionsBuilder(),
    ),
    TargetPlatform.iOS: _YiviPageTransitionsBuilder(
      YiviCupertinoPageTransitionsBuilder(),
    ),
    TargetPlatform.macOS: _YiviPageTransitionsBuilder(
      YiviCupertinoPageTransitionsBuilder(),
    ),
    TargetPlatform.linux: _YiviPageTransitionsBuilder(
      ZoomPageTransitionsBuilder(),
    ),
    TargetPlatform.windows: _YiviPageTransitionsBuilder(
      ZoomPageTransitionsBuilder(),
    ),
    TargetPlatform.fuchsia: _YiviPageTransitionsBuilder(
      ZoomPageTransitionsBuilder(),
    ),
  },
);
